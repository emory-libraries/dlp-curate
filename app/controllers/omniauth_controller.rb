# frozen_string_literal: true

class OmniauthController < Devise::SessionsController
  def new
    if Rails.env.production?
      @origin = stored_location_for(:user) || request.referer
      render :new, layout: false
    else
      super
    end
  end
end
