require "rails_helper"

describe HerokuParser do
  describe ".parse" do
    let(:raw_hook) { FactoryBot.create(:raw_hook, body: payload.to_json) }

    before do
      FactoryBot.create(:webhook_sender, name: "Heroku", parser: "HerokuParser")
    end

    context "with an event about a resource that belongs to the app" do
      let(:payload) do
        {
          action: "update",
          resource: "dyno",
          data: {
            app: {name: "monolithium"},
            name: "web.1",
            type: "web",
            command: "bundle exec puma",
            state: "up"
          }
        }
      end

      it "creates a Hook record with the app name from data.app" do
        hook = HerokuParser.parse(raw_hook)
        expect(hook.message).to eq "monolithium update web bundle exec puma up"
      end
    end

    context "with an event that has no type, command or state" do
      let(:payload) do
        {
          action: "create",
          resource: "release",
          data: {app: {name: "monolithium"}},
          previous_data: {}
        }
      end

      it "creates a Hook record without trailing blanks" do
        hook = HerokuParser.parse(raw_hook)
        expect(hook.message).to eq "monolithium create"
      end
    end

    context "with an app event that turns maintenance on" do
      let(:payload) do
        {
          action: "update",
          resource: "app",
          data: {name: "monolithium", maintenance: true},
          previous_data: {maintenance: false}
        }
      end

      it "creates a Hook record saying maintenance went on" do
        hook = HerokuParser.parse(raw_hook)
        expect(hook.message).to eq "monolithium maintenance on"
      end
    end

    context "with an app event that turns maintenance off" do
      let(:payload) do
        {
          action: "update",
          resource: "app",
          data: {name: "monolithium", maintenance: false},
          previous_data: {maintenance: true}
        }
      end

      it "creates a Hook record saying maintenance went off" do
        hook = HerokuParser.parse(raw_hook)
        expect(hook.message).to eq "monolithium maintenance off"
      end
    end

    context "with an app event that changes something other than maintenance" do
      let(:payload) do
        {
          action: "update",
          resource: "app",
          data: {name: "monolithium", maintenance: false},
          previous_data: {stack: {name: "heroku-22"}}
        }
      end

      it "creates a Hook record with the app name from data" do
        hook = HerokuParser.parse(raw_hook)
        expect(hook.message).to eq "monolithium update"
      end
    end
  end
end
