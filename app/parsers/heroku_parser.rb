class HerokuParser < BaseParser
  HMAC_HEADER_KEY = "HTTP_HEROKU_WEBHOOK_HMAC_SHA256"
  KNOWN_VERSION = "application/vnd.heroku+json; version=3"

  def self.valid_for?(raw_hook)
    actual_hmac = raw_hook.headers[HMAC_HEADER_KEY]
    return false unless actual_hmac.present?

    digest = OpenSSL::Digest.new("sha256")
    secret = Monolithium.config.heroku_secret
    calculated_hmac = OpenSSL::HMAC.digest(digest, secret, raw_hook.body)
    expected_hmac = Base64.encode64(calculated_hmac).strip

    Rack::Utils.secure_compare(actual_hmac, expected_hmac)
  end

  def self.can_parse?(raw_hook)
    header_keys = raw_hook.headers.keys
    version_param = raw_hook.params["version"]
    return false unless header_keys.any? && version_param.present?

    header_keys.include?(HMAC_HEADER_KEY) && version_param == KNOWN_VERSION
  end

  def self.parse(raw_hook)
    payload = JSON.parse(raw_hook.body)
    new(raw_hook, payload).parse
  end

  attr_reader :raw_hook, :payload

  def initialize(raw_hook, payload)
    @raw_hook = raw_hook
    @payload = payload
  end

  def parse
    raw_hook.create_hook(
      message: message,
      webhook_sender: WebhookSender.heroku
    )
  end

  private

  def message
    words = maintenance_toggle? ? maintenance_words : event_words
    words.compact_blank.join(" ")
  end

  def maintenance_toggle?
    payload["resource"] == "app" && previous_data.key?("maintenance")
  end

  def maintenance_words
    [app_name, "maintenance", data["maintenance"] ? "on" : "off"]
  end

  def event_words
    [app_name, payload["action"], data["type"], data["command"], data["state"]]
  end

  def app_name
    data.dig("app", "name") || data["name"]
  end

  def data
    payload["data"]
  end

  def previous_data
    payload["previous_data"] || {}
  end
end
