class AddDynamicToEloSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :elo_settings, :dynamic, :boolean, null: false, default: false
  end
end
