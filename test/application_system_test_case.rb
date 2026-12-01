require 'test_helper'

# Chrome 158 rejects Capybara's wildcard storage reset. This clears cookies, not local storage.
# Remove when Capybara fixes it: https://github.com/teamcapybara/capybara/issues/2865
module ChromeResetCompatibility
  private

  def execute_cdp(command, params = {})
    if command == 'Storage.clearDataForOrigin' && params[:origin] == '*'
      super('Network.clearBrowserCookies')
    else
      super
    end
  end
end

if Gem::Version.new(Capybara::VERSION) > Gem::Version.new('3.40.0')
  raise 'Check whether the Capybara upgrade fixes Chrome resets and remove ChromeResetCompatibility'
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetCompatibility)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [1400, 1400] do |options|
    if ENV['SYSTEM_TEST_DOCKER'] == '1'
      options.binary = ENV.fetch('CHROME_BIN')
      options.add_argument('--no-sandbox')
      options.add_argument('--disable-dev-shm-usage')
    end
  end

  def sign_in_as(player, return_to: root_path)
    visit test_sign_in_path(player, return_to: return_to)

    assert_current_path return_to
  end
end
