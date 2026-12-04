# Fails if WebMock ever stops blocking real requests. Both hosts are on reserved domains
# that never resolve, so even if the guard breaks, nothing reaches a real server: the
# request fails with a DNS error instead, and these examples fail.
RSpec.describe "WebMock guard" do
  it "blocks an unstubbed request" do
    expect { HTTParty.post("https://example.invalid/") }.to raise_error(WebMock::NetConnectNotAllowedError)
  end

  it "blocks an unstubbed request to the GreenID URL used in the request spec" do
    expect { HTTParty.post("https://greenid.test/DynamicFormsService") }.to raise_error(WebMock::NetConnectNotAllowedError)
  end
end
