require 'test_helper'

class EloSettingTest < ActiveSupport::TestCase
  test 'the global setting starts at the existing K factor' do
    setting = EloSetting.current

    assert_equal EloSetting::DEFAULT_K_FACTOR, setting.k_factor
    assert_equal setting, EloSetting.current
  end

  test 'K factor must stay within the slider range' do
    setting = EloSetting.current

    assert setting.update(k_factor: 5)
    assert setting.update(k_factor: 30)
    assert_not setting.update(k_factor: 4)
    assert_not setting.update(k_factor: 31)
  end
end
