module ErrorHandling
  extend ActiveSupport::Concern

  included do
    # Catch-all for bugs, production only so development and specs still show the real error.
    # Declared first because rescue_from checks handlers from the bottom up.
    rescue_from StandardError, with: :unexpected_error if Rails.env.production?

    rescue_from ActiveRecord::RecordNotFound, with: :record_not_found
    rescue_from ActiveRecord::RecordNotUnique, with: :duplicate_record
    rescue_from ActionController::ParameterMissing, with: :empty_form
    rescue_from ActionController::InvalidAuthenticityToken, with: :invalid_authenticity_token
  end

  private

  def record_not_found
    respond_with_error "We couldn't find what you were looking for.", :not_found
  end

  # The uniqueness validation catches duplicates first; this covers two submits racing past it.
  def duplicate_record
    respond_with_error duplicate_message, :conflict, back: true
  end

  # Controllers whose records aren't books override this.
  def duplicate_message = "That book is already in your library."

  # Back to the form the user came from. Nothing was typed, so nothing is lost.
  def empty_form
    respond_with_error "You can't submit an empty form.", :bad_request, back: true
  end

  def invalid_authenticity_token
    respond_with_error "Your form expired. Please try again.", :unprocessable_content
  end

  # Nothing subscribes to Rails.error yet, so the log is where the error and its backtrace end up.
  def unexpected_error(exception)
    Rails.error.report(exception)
    logger.error("Unexpected error: #{exception.full_message(highlight: false)}")
    respond_with_error "Something went wrong. Please try again.", :internal_server_error
  end

  # JSON requests get the message with the status. Browsers are redirected back (back: true) or home.
  def respond_with_error(message, status, back: false)
    if request.format.json?
      render json: { error: message }, status: status
    elsif back
      redirect_back_or_to root_path, alert: message, status: :see_other
    elsif request.path == root_path
      # If the home page itself is what failed, redirecting there would loop forever.
      render file: Rails.public_path.join("500.html"), status: :internal_server_error, layout: false
    else
      redirect_to root_path, alert: message, status: :see_other
    end
  end
end
