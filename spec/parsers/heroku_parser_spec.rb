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

    context "with an event about the app itself" do
      let(:payload) do
        {
          action: "update",
          resource: "app",
          data: {
            name: "monolithium",
            maintenance: true
          }
        }
      end

      it "creates a Hook record with the app name from data" do
        hook = HerokuParser.parse(raw_hook)
        expect(hook.message).to start_with "monolithium update"
      end
    end
  end
end
