RSpec.describe VixVerifyGreenId::Request do
  let(:fixtures_path) { File.expand_path("../fixtures", __dir__) }
  let(:register_verification_xml) { File.read(File.join(fixtures_path, "register_verification_response.xml")) }
  let(:set_fields_xml) { File.read(File.join(fixtures_path, "set_fields_response.xml")) }
  let(:verification_result_xml) { File.read(File.join(fixtures_path, "verification_result_response.xml")) }
  let(:fault_xml) { File.read(File.join(fixtures_path, "fault_response.xml")) }
  let(:xml_headers) { { "Content-Type" => "text/xml" } }

  # A fake URL on the reserved .test domain, which never resolves, so even an unstubbed
  # request can't reach a real host.
  let(:url) { "https://greenid.test/DynamicFormsService" }
  # Made-up credentials. Never put a real account in these specs.
  let(:access) { { url: url, access_code: "test-account", password: "test-password", timeout: 300 } }
  let(:current_address) do
    {
      country: "AU",
      postcode: 2000,
      state: "NSW",
      street_number: "1",
      street_type: "ST",
      street: "Test",
      suburb: "Sydney",
    }
  end
  let(:previous_address) do
    {
      country: "AU",
      postcode: 3000,
      state: "VIC",
      street_number: "2",
      street_type: "RD",
      street: "Sample",
      suburb: "Melbourne",
    }
  end
  # A made-up person. Never use real personal details in these specs.
  let(:person) do
    {
      honorific: "Mx",
      given_name: "Testing",
      middle_names: "Middle",
      surname: "Person",
      date_of_birth: Date.new(1980, 2, 3),
      email_address: "testing.person@example.com",
      home_phone: "0200000000",
      work_phone: "0300000000",
      mobile_phone: "0400000000",
    }
  end
  let(:drivers_licence) do
    { drivers_licence_number: "TEST1234", drivers_licence_card_number: "C0000000", drivers_licence_state_code: "NSW" }
  end
  let(:passport) { { passport_number: "PA0000000", passport_country: "Australia" } }
  let(:medicare) do
    {
      medicare_card_number: "0000000000",
      medicare_reference_number: "1",
      medicare_card_color: "G",
      medicare_card_expiry: "12/2030",
      medicare_middle_initial_on_card: "M",
    }
  end
  let(:entity) { person }
  let(:request) { described_class.new(ref_id: 1, access: access, entity: entity) }

  describe "validations" do
    it "is valid with a ref_id, access and entity" do
      expect(request).to be_valid
    end

    it "requires a ref_id" do
      request.ref_id = nil

      expect(request).not_to be_valid
    end

    it "requires access" do
      request.access = nil

      expect(request).not_to be_valid
    end

    it "requires an entity" do
      request.entity = nil

      expect(request).not_to be_valid
    end
  end

  describe "#access" do
    it "keeps the access Hash after saving and reloading" do
      request.save!

      expect(request.reload.access).to eq(access)
    end
  end

  describe "#entity" do
    it "keeps the entity Hash, including the date of birth, after saving and reloading" do
      request.save!

      expect(request.reload.entity).to eq(entity)
    end
  end

  describe "#account_id" do
    it "returns the access code" do
      expect(request.account_id).to eq("test-account")
    end
  end

  describe "#password" do
    it "returns the access password" do
      expect(request.password).to eq("test-password")
    end
  end

  describe "#req_headers" do
    it "sends and accepts XML" do
      expect(request.req_headers).to eq("Content-Type" => "text/xml", "Accept" => "text/xml")
    end
  end

  describe "#name_hash" do
    it "maps the person's name" do
      expect(request.name_hash).to eq(honorific: "Mx", givenName: "Testing", middleNames: "Middle", surname: "Person")
    end

    context "when the person has no honorific or middle names" do
      let(:entity) { person.except(:honorific, :middle_names) }

      it "sends them as empty strings" do
        expect(request.name_hash).to eq(honorific: "", givenName: "Testing", middleNames: "", surname: "Person")
      end
    end
  end

  describe "#dob_hash" do
    it "splits a Date into day, month and year" do
      expect(request.dob_hash).to eq(day: 3, month: 2, year: 1980)
    end

    context "when the date of birth is a Time" do
      let(:entity) { person.merge(date_of_birth: Time.new(1980, 2, 3, 10, 30)) }

      it "splits it into day, month and year" do
        expect(request.dob_hash).to eq(day: 3, month: 2, year: 1980)
      end
    end

    context "when the date of birth is a String" do
      let(:entity) { person.merge(date_of_birth: "1980-02-03") }

      it "splits it into day, month and year" do
        expect(request.dob_hash).to eq(day: 3, month: 2, year: 1980)
      end
    end
  end

  describe "#build_address" do
    it "maps an address to GreenID's field names" do
      expect(request.build_address(current_address)).to eq(
        country: "AU",
        postcode: 2000,
        state: "NSW",
        streetName: "Test",
        streetNumber: "1",
        streetType: "ST",
        suburb: "Sydney",
      )
    end
  end

  describe "#register_verification" do
    it "builds the registration fields" do
      expect(request.register_verification).to eq(
        accountId: "test-account",
        password: "test-password",
        ruleId: "default",
        name: { honorific: "Mx", givenName: "Testing", middleNames: "Middle", surname: "Person" },
        email: "testing.person@example.com",
        dob: { day: 3, month: 2, year: 1980 },
        homePhone: "0200000000",
        workPhone: "0300000000",
        mobilePhone: "0400000000",
        generateVerificationToken: true,
      )
    end

    context "when the person has no email or phone numbers" do
      let(:entity) { person.except(:email_address, :home_phone, :work_phone, :mobile_phone) }

      it "sends them as empty strings" do
        expect(request.register_verification.values_at(:email, :homePhone, :workPhone, :mobilePhone)).to eq(["", "", "", ""])
      end
    end

    context "when the person has a current and a previous address" do
      let(:entity) { person.merge(current_address: current_address, previous_address: previous_address) }

      it "includes the current address" do
        expect(request.register_verification[:currentResidentialAddress]).to eq(request.build_address(current_address))
      end

      it "includes the previous address" do
        expect(request.register_verification[:previousResidentialAddress]).to eq(request.build_address(previous_address))
      end
    end

    context "when the person has no addresses" do
      it "leaves both addresses out" do
        expect(request.register_verification.keys).not_to include(:currentResidentialAddress, :previousResidentialAddress)
      end
    end
  end

  describe "#source_field_values" do
    context "when the person has no ID documents" do
      it "returns no sources" do
        expect(request.source_field_values).to eq([])
      end
    end

    context "when the person has a driver's licence" do
      let(:entity) { person.merge(drivers_licence) }

      it "uses the licence state for the source key" do
        expect(request.source_field_values.first[:key]).to eq("nswregodvs")
      end

      it "sends the licence fields" do
        expect(request.source_field_values.first[:values]).to eq(
          [
            { name: "greenid_nswregodvs_number", value: "TEST1234" },
            { name: "greenid_nswregodvs_cardnumber", value: "C0000000" },
            { name: "greenid_nswregodvs_givenname", value: "Testing" },
            { name: "greenid_nswregodvs_middlenames", value: "Middle" },
            { name: "greenid_nswregodvs_surname", value: "Person" },
            { name: "greenid_nswregodvs_dob", value: Date.new(1980, 2, 3) },
            { name: "greenid_nswregodvs_tandc", value: "on" },
          ]
        )
      end
    end

    context "when the person has an Australian passport" do
      let(:entity) { person.merge(passport) }

      it "uses the passport source key" do
        expect(request.source_field_values.first[:key]).to eq("passportdvs")
      end

      it "sends the passport fields" do
        expect(request.source_field_values.first[:values]).to eq(
          [
            { name: "greenid_passportdvs_number", value: "PA0000000" },
            { name: "greenid_passportdvs_givenname", value: "Testing" },
            { name: "greenid_passportdvs_middlenames", value: "Middle" },
            { name: "greenid_passportdvs_surname", value: "Person" },
            { name: "greenid_passportdvs_dob", value: Date.new(1980, 2, 3) },
            { name: "greenid_passportdvs_tandc", value: "on" },
          ]
        )
      end
    end

    context "when the person has a foreign passport" do
      let(:entity) { person.merge(passport).merge(passport_country: "New Zealand") }

      it "still uses the passport source key" do
        expect(request.source_field_values.first[:key]).to eq("passportdvs")
      end

      it "sends the visa field names" do
        expect(request.source_field_values.first[:values].map { |field| field[:name] }).to all(start_with("greenid_visadvs_"))
      end
    end

    context "when the person has a Medicare card" do
      let(:entity) { person.merge(medicare) }

      it "uses the Medicare source key" do
        expect(request.source_field_values.first[:key]).to eq("medicaredvs")
      end

      it "sends the Medicare fields, with the middle initial in the name on the card" do
        expect(request.source_field_values.first[:values]).to eq(
          [
            { name: "greenid_medicaredvs_middleInitialOnCard", value: "M" },
            { name: "greenid_medicaredvs_number", value: "0000000000" },
            { name: "greenid_medicaredvs_nameOnCard", value: "Testing M Person" },
            { name: "greenid_medicaredvs_cardColour", value: "G" },
            { name: "greenid_medicaredvs_individualReferenceNumber", value: "1" },
            { name: "greenid_medicaredvs_expiry", value: "12/2030" },
            { name: "greenid_medicaredvs_dob", value: Date.new(1980, 2, 3) },
            { name: "greenid_medicaredvs_tandc", value: "on" },
          ]
        )
      end
    end

    context "when the person has a Medicare card and no middle names" do
      let(:entity) { person.except(:middle_names).merge(medicare) }

      it "leaves the middle initial out of the name on the card" do
        name_on_card = request.source_field_values.first[:values].find { |field| field[:name] == "greenid_medicaredvs_nameOnCard" }

        expect(name_on_card[:value]).to eq("Testing Person")
      end
    end

    context "when the person has a licence, a passport and a Medicare card" do
      let(:entity) { person.merge(drivers_licence).merge(passport).merge(medicare) }

      it "returns one source for each, in order" do
        expect(request.source_field_values.map { |source| source[:key] }).to eq(["nswregodvs", "passportdvs", "medicaredvs"])
      end
    end
  end

  describe "#add_envelope" do
    let(:envelope) { Nokogiri::XML(request.add_envelope("<dyn:test>body</dyn:test>")) }

    it "wraps the message in a SOAP body" do
      expect(envelope.at_xpath("//soapenv:Body/dyn:test", envelope.root.namespaces).text).to eq("body")
    end

    it "declares the GreenID dynamic form namespace" do
      expect(envelope.root.namespaces["xmlns:dyn"]).to eq("http://dynamicform.services.registrations.edentiti.com/")
    end
  end

  describe "#to_soap" do
    let(:entity) { person.merge(current_address: current_address) }
    let(:envelope) { Nokogiri::XML(request.to_soap) }
    let(:namespaces) { envelope.root.namespaces }

    it "builds a registerVerification call" do
      expect(envelope.at_xpath("//soapenv:Body/dyn:registerVerification", namespaces)).not_to be_nil
    end

    it "includes the account id" do
      expect(envelope.at_xpath("//dyn:registerVerification/accountId", namespaces).text).to eq("test-account")
    end

    it "includes the person's name" do
      expect(envelope.at_xpath("//dyn:registerVerification/name/givenName", namespaces).text).to eq("Testing")
    end

    it "includes the date of birth" do
      expect(envelope.at_xpath("//dyn:registerVerification/dob/year", namespaces).text).to eq("1980")
    end

    it "includes the current address" do
      expect(envelope.at_xpath("//dyn:registerVerification/currentResidentialAddress/suburb", namespaces).text).to eq("Sydney")
    end

    it "stores the envelope on the request" do
      request.to_soap

      expect(request.soap).to include("dyn:registerVerification")
    end

    it "stores the body without an XML declaration" do
      request.to_soap

      expect(request.xml).not_to include("<?xml")
    end

    context "when there is no entity" do
      let(:entity) { nil }

      it "returns a message instead of an envelope" do
        expect(request.to_soap).to eq("No entity details - set your entity hash")
      end
    end
  end

  describe "#set_fields" do
    let(:entity) { person.merge(drivers_licence) }
    let(:source) { request.source_field_values.first }

    before { request.build_registration_response(verification_id: "TestId01") }

    it "builds the setFields call for one source" do
      expect(request.set_fields(source)).to eq(
        accountId: "test-account",
        password: "test-password",
        verificationId: "TestId01",
        sourceId: "nswregodvs",
        inputFields: source[:values],
      )
    end
  end

  describe "#source_xml_body" do
    let(:entity) { person.merge(drivers_licence) }
    let(:source) { request.source_field_values.first }
    let(:body) { Nokogiri::XML(request.add_envelope(request.source_xml_body(source))) }
    let(:namespaces) { body.root.namespaces }

    before { request.build_registration_response(verification_id: "TestId01") }

    it "names the source" do
      expect(body.at_xpath("//dyn:setFields/sourceId", namespaces).text).to eq("nswregodvs")
    end

    it "sends each field as an input" do
      expect(body.xpath("//dyn:setFields/inputFields/input", namespaces).size).to eq(7)
    end

    it "sends the field name and value" do
      first_input = body.at_xpath("//dyn:setFields/inputFields/input", namespaces)

      expect([first_input.at_xpath("name").text, first_input.at_xpath("value").text]).to eq(["greenid_nswregodvs_number", "TEST1234"])
    end
  end

  describe "#verification_result_body" do
    let(:body) { Nokogiri::XML(request.add_envelope(request.verification_result_body("TestId01"))) }

    it "asks for the result of the verification" do
      expect(body.at_xpath("//dyn:getVerificationResult/verificationId", body.root.namespaces).text).to eq("TestId01")
    end
  end

  describe "#mandatory_values_empty?" do
    it "is true when a value is nil" do
      expect(request.mandatory_values_empty?(given_name: "Testing", surname: nil)).to be(true)
    end

    it "is true when a value is an empty string" do
      expect(request.mandatory_values_empty?(given_name: "Testing", surname: "")).to be(true)
    end

    it "is false when every value is filled in" do
      expect(request.mandatory_values_empty?(given_name: "Testing", surname: "Person")).to be(false)
    end
  end

  describe "#post" do
    before do
      stub_request(:post, url).with(body: /dyn:registerVerification/).to_return(status: 200, body: register_verification_xml, headers: xml_headers)
      stub_request(:post, url).with(body: /dyn:setFields/).to_return(status: 200, body: set_fields_xml, headers: xml_headers)
      stub_request(:post, url).with(body: /dyn:getVerificationResult/).to_return(status: 200, body: verification_result_xml, headers: xml_headers)
      request.save!
    end

    context "when the person has no ID documents" do
      it "registers the verification" do
        request.post

        expect(a_request(:post, url).with(body: /dyn:registerVerification/)).to have_been_made.once
      end

      it "sends no source fields" do
        request.post

        expect(a_request(:post, url).with(body: /dyn:setFields/)).not_to have_been_made
      end

      it "does not ask for the verification result" do
        request.post

        expect(a_request(:post, url).with(body: /dyn:getVerificationResult/)).not_to have_been_made
      end

      it "returns the registration answer" do
        expect(request.post.body).to eq(register_verification_xml)
      end

      it "saves the registration answer" do
        request.post

        expect(request.registration_response.reload.xml).to eq(register_verification_xml)
      end

      it "saves the status code" do
        request.post

        expect(request.registration_response.reload.code).to eq(200)
      end

      it "saves the call as a success" do
        request.post

        expect(request.registration_response.reload.success).to be(true)
      end

      it "saves the verification id" do
        request.post

        expect(request.registration_response.reload.verification_id).to eq("TestId01")
      end

      it "saves the verification token" do
        request.post

        expect(request.registration_response.reload.verification_token).to eq("test-verification-token-0000000000000000")
      end
    end

    context "when the person has a licence and a passport" do
      let(:entity) { person.merge(drivers_licence).merge(passport) }

      it "registers the verification" do
        request.post

        expect(a_request(:post, url).with(body: /dyn:registerVerification/)).to have_been_made.once
      end

      it "sends the licence fields" do
        request.post

        expect(a_request(:post, url).with(body: %r{<sourceId>nswregodvs</sourceId>})).to have_been_made.once
      end

      it "sends the passport fields" do
        request.post

        expect(a_request(:post, url).with(body: %r{<sourceId>passportdvs</sourceId>})).to have_been_made.once
      end

      it "asks for the verification result with the registered verification id" do
        request.post

        expect(a_request(:post, url).with(body: %r{<dyn:getVerificationResult>.*<verificationId>TestId01</verificationId>}m)).to have_been_made.once
      end

      it "returns the verification result" do
        expect(request.post.body).to eq(verification_result_xml)
      end
    end

    context "when the registration fails" do
      let(:entity) { person.merge(drivers_licence) }

      before do
        stub_request(:post, url).with(body: /dyn:registerVerification/).to_return(status: 500, body: fault_xml, headers: xml_headers)
      end

      it "sends no source fields" do
        request.post

        expect(a_request(:post, url).with(body: /dyn:setFields/)).not_to have_been_made
      end

      it "returns the failed answer" do
        expect(request.post.code).to eq(500)
      end

      it "saves the call as a failure" do
        request.post

        expect(request.registration_response.reload.success).to be(false)
      end
    end
  end

  describe "#post without an entity" do
    let(:entity) { nil }

    it "returns a message without calling GreenID" do
      expect(request.post).to eq("No soap envelope to post! - run to_soap")
    end
  end

  describe "#current_status" do
    before do
      request.save!
      VixVerifyGreenId::Response.create!(request_id: request.id, xml: verification_result_xml, code: 200, success: true)
    end

    it "asks GreenID for the result of the stored verification" do
      stub_request(:post, url).with(body: /dyn:getVerificationResult/).to_return(status: 200, body: verification_result_xml, headers: xml_headers)

      request.current_status

      expect(a_request(:post, url).with(body: %r{<verificationId>TestId01</verificationId>})).to have_been_made.once
    end

    it "returns the overall verification status" do
      stub_request(:post, url).with(body: /dyn:getVerificationResult/).to_return(status: 200, body: verification_result_xml, headers: xml_headers)

      expect(request.current_status).to eq("VERIFIED_WITH_CHANGES")
    end

    it "returns nil when the call fails" do
      stub_request(:post, url).with(body: /dyn:getVerificationResult/).to_return(status: 500, body: fault_xml, headers: xml_headers)

      expect(request.current_status).to be_nil
    end

    it "returns nil when the answer has no status" do
      stub_request(:post, url).with(body: /dyn:getVerificationResult/).to_return(status: 200, body: set_fields_xml, headers: xml_headers)

      expect(request.current_status).to be_nil
    end
  end
end
