class CreateEloSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :elo_settings do |t|
      t.integer :k_factor, null: false, default: 24

      t.timestamps
    end
  end
end
