# frozen_string_literal: true

class TeamsController < ApplicationController
  include SeasonScoped

  before_action :require_sign_in
  before_action :set_team, only: %i[show edit update]
  before_action :require_team_captain_or_admin, only: %i[edit update]

  def index
    @season = current_season
    @rows = Standings.new(@season, lifetime: lifetime_period?).rows
  end

  def show
    load_standing
    @roster_spots = @season.roster_spots.where(team: @team).includes(:player).sort_by { |spot| spot.player.full_name }
    @matches = @team.matches_in(@season).chronological
                    .includes(:season, :match_night, :home_team, :away_team, lineups: :games)
  end

  def edit; end

  def update
    if @team.update(team_params)
      destination = if params.dig(:team, :logo).present?
                      edit_season_team_path(@season, @team)
                    else
                      season_team_path(@season, @team)
                    end
      redirect_to destination, notice: t('.updated')
    else
      render :edit, status: :unprocessable_content
    end
  end

  private

  def set_team
    @season = current_season
    @team = Team.find(params.expect(:id))
  end

  def require_team_captain_or_admin
    return if admin? || current_player.captain_of_team?(@season, @team.id)

    redirect_to root_path, alert: t('authentication.require_captain_or_admin')
  end

  def team_params
    params.expect(team: %i[name logo])
  end

  def load_standing
    rows = Standings.new(@season).rows
    @row = rows.find { |row| row.team == @team }
    @rank = rows.index(@row)&.succ
  end
end
