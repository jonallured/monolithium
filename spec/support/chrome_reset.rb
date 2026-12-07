# Capybara 3.40.0 resets a Chrome session by sending CDP
# Storage.clearDataForOrigin with origin "*", which Chrome 158 rejects as "* is
# not a valid URL". The failed reset fails every spec that runs after the first
# js: true one. Clear cookies with the call Capybara itself falls back to. The
# app keeps nothing in local or session storage, so cookies are all a reset
# needs to clear. Drop this once Capybara ships a fix.
module ChromeResetWithoutWildcardOrigin
  private

  def execute_cdp(cmd, params = {})
    if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
      super("Network.clearBrowserCookies")
    else
      super
    end
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcardOrigin)
