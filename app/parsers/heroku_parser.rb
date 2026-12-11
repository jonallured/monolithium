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
    parsed = JSON.parse(raw_hook.body)

    raw_hook.create_hook(
      message: message_for(parsed),
      webhook_sender: WebhookSender.heroku
    )
  end

  def self.message_for(parsed)
    data = parsed["data"]
    app_name = data.dig("app", "name") || data["name"]

    words = if maintenance_toggle?(parsed)
      [app_name, "maintenance", data["maintenance"] ? "on" : "off"]
    else
      [app_name, parsed["action"], data["type"], data["command"], data["state"]]
    end

    words.compact_blank.join(" ")
  end

  def self.maintenance_toggle?(parsed)
    previous_data = parsed["previous_data"] || {}
    parsed["resource"] == "app" && previous_data.key?("maintenance")
  end
end
