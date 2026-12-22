# frozen_string_literal: true

class OmniauthCallbacksController < Devise::OmniauthCallbacksController
  skip_before_action :verify_authenticity_token, only: :saml

  def saml
    @user = User.from_omniauth(request.env["omniauth.auth"])

    if @user.persisted?
      sign_in @user
      # This will help the user go back to where they came.
      # Refer: https://github.com/omniauth/omniauth/wiki/Saving-User-Location
      origin = request.env["omniauth.origin"]
      origin = nil if origin.blank? || origin.end_with?(new_user_session_path)

      redirect_to origin || stored_location_for(:user) || hyrax.dashboard_path
      set_flash_message(:notice, :success, kind: "SAML") if is_flashing_format?
    else
      redirect_to root_path
      set_flash_message(:notice, :failure, kind: "SAML", reason: "you aren't authorized to use this application.") if is_flashing_format?
    end
  end
end
