class ApplicationController < ActionController::Base
  include Authentication
  include ErrorHandling

  # Reject POST/PATCH/DELETE requests that don't carry this session's CSRF token.
  # The raised InvalidAuthenticityToken is caught by ErrorHandling ("Your form expired").
  # Rails enables this by default; it's declared here so the behavior is visible.
  protect_from_forgery with: :exception

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  private

  # Like params.expect, but a form with every field left blank counts as missing,
  # so ErrorHandling sends the user back to it with "You can't submit an empty form."
  def expect_form(key, fields)
    permitted = params.expect(key => fields)
    raise ActionController::ParameterMissing.new(key) if permitted.values.all?(&:blank?)

    permitted
  end
end
