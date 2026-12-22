class AddLogoKeyToTeams < ActiveRecord::Migration[8.1]
  def up
    add_column :teams, :logo_key, :string
    backfill_logo_keys
  end

  def down
    remove_column :teams, :logo_key
  end

  private

  def backfill_logo_keys
    select_all('SELECT id, name FROM teams').each do |team|
      key = connection.quote(team.fetch('name').parameterize)
      id = connection.quote(team.fetch('id'))
      execute("UPDATE teams SET logo_key = #{key} WHERE id = #{id}")
    end
  end
end
