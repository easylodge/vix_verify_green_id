RSpec.describe VixVerifyGreenId::RegistrationResponse do
  let(:fixtures_path) { File.expand_path("../fixtures", __dir__) }
  let(:register_verification_xml) { File.read(File.join(fixtures_path, "register_verification_response.xml")) }
  let(:set_fields_xml) { File.read(File.join(fixtures_path, "set_fields_response.xml")) }
  let(:fault_xml) { File.read(File.join(fixtures_path, "fault_response.xml")) }

  describe "#initialize" do
    it "builds a registration response with no options" do
      expect(described_class.new.headers).to be_nil
    end

    it "keeps headers that are already a Hash" do
      registration_response = described_class.new(headers: { "content-type" => "text/xml" })

      expect(registration_response.headers).to eq("content-type" => "text/xml")
    end

    it "converts headers that respond to to_h into a Hash" do
      registration_response = described_class.new(headers: [["content-type", "text/xml"]])

      expect(registration_response.headers).to eq("content-type" => "text/xml")
    end

    it "replaces headers that cannot be converted with an empty Hash" do
      registration_response = described_class.new(headers: "not headers")

      expect(registration_response.headers).to eq({})
    end
  end

  describe "#headers" do
    it "keeps the headers after saving and reloading" do
      registration_response = described_class.create!(headers: { "content-type" => "text/xml" }, code: 200, success: true)

      expect(registration_response.reload.headers).to eq("content-type" => "text/xml")
    end
  end

  describe "#to_hash" do
    it "parses the XML into a Hash" do
      registration_response = described_class.new(xml: register_verification_xml)

      expect(registration_response.to_hash.dig("Envelope", "Body", "registerVerificationResponse", "return", "verificationResult", "verificationId")).to eq("TestId01")
    end

    it "returns a message when there is no XML" do
      expect(described_class.new(xml: nil).to_hash).to eq("No hash was created because there was no xml")
    end
  end

  describe "#error" do
    it "returns the raw XML when the call failed" do
      registration_response = described_class.new(xml: fault_xml, success: false)

      expect(registration_response.error).to eq(fault_xml)
    end

    it "returns no error when the call succeeded" do
      registration_response = described_class.new(xml: register_verification_xml, success: true)

      expect(registration_response.error).to eq("No error")
    end

    it "returns no error when there is no XML" do
      registration_response = described_class.new(xml: nil, success: false)

      expect(registration_response.error).to eq("No error")
    end
  end

  describe "#raw_result" do
    it "returns the registerVerification result" do
      registration_response = described_class.new(xml: register_verification_xml)

      expect(registration_response.raw_result.dig("verificationResult", "overallVerificationStatus")).to eq("IN_PROGRESS")
    end

    it "returns an empty Hash for a different answer" do
      registration_response = described_class.new(xml: set_fields_xml)

      expect(registration_response.raw_result).to eq({})
    end

    it "returns an empty Hash when there is no XML" do
      expect(described_class.new(xml: nil).raw_result).to eq({})
    end
  end

  describe "#result_indicator" do
    it "returns the overall verification status" do
      registration_response = described_class.new(xml: register_verification_xml)

      expect(registration_response.result_indicator).to eq("IN_PROGRESS")
    end

    it "returns nil for a different answer" do
      registration_response = described_class.new(xml: set_fields_xml)

      expect(registration_response.result_indicator).to be_nil
    end

    it "returns nil when there is no XML" do
      expect(described_class.new(xml: nil).result_indicator).to be_nil
    end
  end

  describe "#result_verification_id" do
    it "returns the verification id" do
      registration_response = described_class.new(xml: register_verification_xml)

      expect(registration_response.result_verification_id).to eq("TestId01")
    end

    it "returns nil for a different answer" do
      registration_response = described_class.new(xml: set_fields_xml)

      expect(registration_response.result_verification_id).to be_nil
    end

    it "returns nil when there is no XML" do
      expect(described_class.new(xml: nil).result_verification_id).to be_nil
    end
  end

  describe "#result_verification_token" do
    it "returns the verification token" do
      registration_response = described_class.new(xml: register_verification_xml)

      expect(registration_response.result_verification_token).to eq("test-verification-token-0000000000000000")
    end

    it "returns nil for a different answer" do
      registration_response = described_class.new(xml: set_fields_xml)

      expect(registration_response.result_verification_token).to be_nil
    end

    it "returns nil when there is no XML" do
      expect(described_class.new(xml: nil).result_verification_token).to be_nil
    end
  end
end
