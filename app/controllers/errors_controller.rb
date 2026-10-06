class ErrorsController < ApplicationController
  allow_unauthenticated_access

  def not_found
    respond_with_error "That page doesn't exist.", :not_found
  end
end
