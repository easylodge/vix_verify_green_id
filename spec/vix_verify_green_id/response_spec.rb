RSpec.describe VixVerifyGreenId::Response do
  let(:fixtures_path) { File.expand_path("../fixtures", __dir__) }
  let(:set_fields_xml) { File.read(File.join(fixtures_path, "set_fields_response.xml")) }
  let(:verification_result_xml) { File.read(File.join(fixtures_path, "verification_result_response.xml")) }
  let(:single_source_xml) { File.read(File.join(fixtures_path, "verification_result_single_source_response.xml")) }
  let(:fault_xml) { File.read(File.join(fixtures_path, "fault_response.xml")) }

  describe "#initialize" do
    it "keeps headers that are already a Hash" do
      response = described_class.new(headers: { "content-type" => "text/xml" })

      expect(response.headers).to eq("content-type" => "text/xml")
    end

    it "converts headers that respond to to_h into a Hash" do
      response = described_class.new(headers: [["content-type", "text/xml"]])

      expect(response.headers).to eq("content-type" => "text/xml")
    end

    it "replaces headers that cannot be converted with an empty Hash" do
      response = described_class.new(headers: "not headers")

      expect(response.headers).to eq({})
    end

    it "builds a response with no options" do
      pending("initialize calls [] on nil when no options are given")

      expect(described_class.new.headers).to be_nil
    end
  end

  describe "#headers" do
    it "keeps the headers after saving and reloading" do
      response = described_class.create!(headers: { "content-type" => "text/xml" }, code: 200, success: true)

      expect(response.reload.headers).to eq("content-type" => "text/xml")
    end
  end

  describe "#to_hash" do
    it "parses the XML into a Hash" do
      response = described_class.new(xml: set_fields_xml)

      expect(response.to_hash.dig("Envelope", "Body", "setFieldsResponse", "return", "checkResult", "state")).to eq("VERIFIED_WITH_CHANGES")
    end

    it "returns a message when there is no XML" do
      expect(described_class.new(xml: nil).to_hash).to eq("No hash was created because there was no xml")
    end
  end

  describe "#error" do
    it "returns the fault details when the call failed" do
      response = described_class.new(xml: fault_xml, success: false)

      expect(response.error).to eq("The given name is required")
    end

    it "returns no error when the call succeeded" do
      response = described_class.new(xml: verification_result_xml, success: true)

      expect(response.error).to eq("No error")
    end

    it "returns no error when there is no XML" do
      response = described_class.new(xml: nil, success: false)

      expect(response.error).to eq("No error")
    end
  end

  describe "#raw_result" do
    it "returns the setFields result" do
      response = described_class.new(xml: set_fields_xml)

      expect(response.raw_result.dig("checkResult", "state")).to eq("VERIFIED_WITH_CHANGES")
    end

    it "returns an empty Hash for a verification result" do
      response = described_class.new(xml: verification_result_xml)

      expect(response.raw_result).to eq({})
    end

    it "returns an empty Hash when there is no XML" do
      expect(described_class.new(xml: nil).raw_result).to eq({})
    end
  end

  describe "#result_indicator" do
    it "returns the overall verification status from a setFields result" do
      response = described_class.new(xml: set_fields_xml)

      expect(response.result_indicator).to eq("VERIFIED_WITH_CHANGES")
    end

    it "returns nil for a verification result" do
      response = described_class.new(xml: verification_result_xml)

      expect(response.result_indicator).to be_nil
    end

    it "returns nil when there is no XML" do
      expect(described_class.new(xml: nil).result_indicator).to be_nil
    end
  end

  describe "#result_verification_id" do
    it "returns the verification id from a verification result" do
      response = described_class.new(xml: verification_result_xml)

      expect(response.result_verification_id).to eq("TestId01")
    end

    it "returns nil for a setFields result" do
      response = described_class.new(xml: set_fields_xml)

      expect(response.result_verification_id).to be_nil
    end

    it "returns nil when there is no XML" do
      expect(described_class.new(xml: nil).result_verification_id).to be_nil
    end
  end

  describe "#source_list" do
    it "lists every source that was checked, skipping empty ones" do
      response = described_class.new(xml: verification_result_xml)

      expect(response.source_list).to eq(
        [
          { name: "DVS NSW driver's licence", passed: "true", state: "VERIFIED" },
          { name: "DVS Australian Passport", passed: "false", state: "FAILED" },
        ]
      )
    end

    it "lists a single source" do
      response = described_class.new(xml: single_source_xml)

      expect(response.source_list).to eq([{ name: "DVS Australian Passport", passed: "true", state: "VERIFIED" }])
    end

    it "raises for a setFields result" do
      response = described_class.new(xml: set_fields_xml)

      expect { response.source_list }.to raise_error(NoMethodError)
    end
  end
end
