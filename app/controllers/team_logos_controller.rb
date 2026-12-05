# frozen_string_literal: true

class TeamLogosController < ApplicationController
  before_action :require_sign_in
  before_action :set_team

  def show
    return head :not_found unless @team.logo.attached?

    response.headers['X-Content-Type-Options'] = 'nosniff'
    send_data @team.logo.download, type: @team.logo.content_type, disposition: 'inline'
  end

  def update
    season = Season.find(params.expect(:season_id))
    return head :forbidden unless can_edit_team_logo?(season, @team)

    upload = params.permit(team: [:logo]).dig(:team, :logo)
    destination = season_team_path(season, @team)
    replacement = logo_attributes(upload)
    if replacement
      @team.with_lock { @team.update!(logo: replacement) }
      redirect_to destination, notice: t('team_logos.saved'), status: :see_other
    else
      redirect_to destination, alert: t('team_logos.invalid'), status: :see_other
    end
  end

  private

  def set_team
    @team = Team.find(params.expect(:team_id))
  end

  def logo_attributes(upload)
    return unless upload.is_a?(ActionDispatch::Http::UploadedFile) && upload.size.between?(1, Team::MAX_LOGO_BYTES)

    content_type = Marcel::MimeType.for(upload.tempfile)
    return unless Team::LOGO_TYPES.include?(content_type)

    upload.rewind
    { io: upload.tempfile, filename: upload.original_filename, content_type: content_type, identify: false }
  end
end
