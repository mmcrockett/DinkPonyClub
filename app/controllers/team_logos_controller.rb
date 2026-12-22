# frozen_string_literal: true

class TeamLogosController < ApplicationController
  def show
    team = Team.find(params.expect(:id))
    return head :not_found unless team.logo.attached?

    response.headers['X-Content-Type-Options'] = 'nosniff'
    send_data team.logo.download, type: team.logo.content_type, disposition: 'inline'
  end
end
