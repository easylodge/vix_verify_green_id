require "vcr"

# Specs never talk to GreenID, the test environment included. Every response comes
# from a hand-written cassette in spec/cassettes, built from the GreenID SOAP API
# (lib/assets/GreenID-Dynamic-Forms-V2-API-soapui-project.xml). There is no way to
# record a cassette: write it by hand, with synthetic data only.
#
# Raised for any request a cassette doesn't answer. It inherits from Exception, not
# StandardError, so a bare `rescue` in the gem or the host app can't swallow it.
class RealRequestBlocked < Exception; end # rubocop:disable Lint/InheritException

module GreenIdCassettes
  # GreenID is SOAP: every call is a POST to the same URL, so the method and URI can't
  # tell the calls apart. This reads the operation out of the SOAP body
  # (registerVerification, setFields, getVerificationResult) along with the
  # verification and source ids where the call has them. A cassette's request body
  # only needs those elements.
  def self.call_signature(request)
    operation = Nokogiri::XML(request.body.to_s).at_xpath("//*[local-name()='Body']/*[1]")
    return unless operation

    [operation.name, operation.at_xpath("verificationId")&.text, operation.at_xpath("sourceId")&.text]
  end
end

VCR.configure do |config|
  config.cassette_library_dir = File.expand_path("../cassettes", __dir__)
  config.hook_into :webmock
  config.configure_rspec_metadata!
  config.ignore_localhost = false
  config.allow_http_connections_when_no_cassette = false

  config.register_request_matcher(:greenid_call) do |sent, recorded|
    signature = GreenIdCassettes.call_signature(sent)
    !signature.nil? && signature == GreenIdCassettes.call_signature(recorded)
  end

  config.default_cassette_options = {
    record: :none,
    match_requests_on: [:method, :uri, :greenid_call],
    allow_unused_http_interactions: false
  }

  # Once VCR is loaded it, not WebMock, decides whether a request goes out. This hook
  # runs before that decision, so a cassette with `record: :all`, an `ignore_hosts`
  # entry or a missing cassette still can't send anything.
  config.before_http_request do |request|
    next if request.stubbed_by_vcr? || request.externally_stubbed?

    raise RealRequestBlocked,
      "Blocked a real #{request.method.upcase} #{request.uri} (#{request.type}). " \
      "Add a hand-written cassette."
  end
end
