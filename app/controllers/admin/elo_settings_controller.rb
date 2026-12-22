# frozen_string_literal: true

module Admin
  class EloSettingsController < ApplicationController
    before_action :require_admin
    before_action :set_elo_setting

    def show
      prepare_preview
    end

    def update
      if @elo_setting.update(elo_setting_params)
        redirect_to admin_elo_setting_path, notice: t('.saved')
      else
        @elo_setting.k_factor = @elo_setting.k_factor_in_database
        @elo_setting.dynamic = @elo_setting.dynamic_in_database
        prepare_preview
        render :show, status: :unprocessable_content
      end
    end

    def preview
      @preview_season = Season.find_by(id: params[:season])
      setting = EloSetting.new(k_factor: params.expect(:k_factor), dynamic: params.fetch(:dynamic, false))

      if setting.invalid?
        render json: { errors: setting.errors.full_messages }, status: :unprocessable_content
      else
        render_elo_preview(setting, params.expect(player_ids: []))
      end
    end

    private

    def set_elo_setting
      @elo_setting = EloSetting.current
    end

    def elo_setting_params
      params.expect(elo_setting: %i[k_factor dynamic])
    end

    def prepare_preview
      @preview_season = EloRatingPreview.latest_season
      @preview_rows = EloRatingPreview.new(@preview_season).rows if @preview_season
    end

    def render_elo_preview(setting, player_ids)
      return render_preview_unavailable unless valid_sample?(player_ids)

      ratings = PlayerRatings.new(@preview_season, k_factor: setting.k_factor, dynamic: setting.dynamic)
      preview = player_ids.index_with { |id| ratings.for(id.to_i)&.elo&.round }
      return render_preview_unavailable if preview.value?(nil)

      render json: preview
    end

    def render_preview_unavailable
      render json: { error: 'preview_unavailable' }, status: :unprocessable_content
    end

    def valid_sample?(player_ids)
      @preview_season && player_ids.size.between?(1, EloRatingPreview::SAMPLE_SIZE) &&
        player_ids.uniq.size == player_ids.size &&
        player_ids.all? { |id| id.is_a?(String) && id.match?(/\A[1-9]\d*\z/) } &&
        Player.where(id: player_ids).count == player_ids.size
    end
  end
end
