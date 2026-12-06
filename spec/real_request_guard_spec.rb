# Fails if a spec could ever send a real request.
#
# Nothing here can reach GreenID even if the guard breaks: the GreenID host is only
# checked with a lookup that sends nothing, and every request actually made goes to a
# reserved domain that never resolves (.invalid).
RSpec.describe "Real request guard" do
  let(:unreachable) { "https://greenid.invalid/DynamicFormsService" }

  it "blocks a request outside a cassette" do
    expect { HTTParty.post(unreachable) }.to raise_error(RealRequestBlocked)
  end

  it "blocks an unmatched request inside a cassette" do
    VCR.use_cassette("guard/empty") do
      expect { HTTParty.post(unreachable) }.to raise_error(RealRequestBlocked)
    end
  end

  it "blocks a request even if a cassette asks to record" do
    VCR.use_cassette("guard/record_all", record: :all) do
      expect { HTTParty.post(unreachable) }.to raise_error(RealRequestBlocked)
    end
    expect(File).not_to exist(File.join(VCR.configuration.cassette_library_dir, "guard/record_all.yml"))
  end

  it "blocks a request to an ignored host" do
    VCR.configuration.ignore_hosts("greenid.invalid")
    expect { HTTParty.post(unreachable) }.to raise_error(RealRequestBlocked)
  ensure
    VCR.configuration.unignore_hosts("greenid.invalid")
  end

  # Turning VCR off doesn't skip the hook, and WebMock's own block sits behind it
  # (checked in the next example).
  it "blocks a request with VCR turned off" do
    VCR.turned_off do
      expect { HTTParty.post(unreachable) }.to raise_error(RealRequestBlocked)
    end
  end

  # The GreenID test environment from the README.
  it "would block the GreenID test host" do
    url = "https://test.edentiti.com/Registrations-Registrations/DynamicFormsServiceV2"

    expect(VCR.real_http_connections_allowed?).to be(false)
    expect(WebMock.net_connect_allowed_without_vcr?(URI(url))).to be_falsey
  end

  it "stops VixVerifyGreenId::Request#post" do
    request = VixVerifyGreenId::Request.new(
      ref_id: 1,
      access: { url: unreachable, access_code: "test-account", password: "test-password" },
      entity: { given_name: "Testing", surname: "Person", date_of_birth: Date.new(1980, 2, 3) }
    )

    expect { request.post }.to raise_error(RealRequestBlocked)
  end
end
