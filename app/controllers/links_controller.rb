class LinksController < ApplicationController
  allow_unauthenticated_access only: :index
  before_action :set_link, only: %i[ show edit update destroy toggle_read ]

  # Signed-out visitors get the welcome page instead of being sent to sign in. JSON has no welcome page.
  def index
    return request.format.json? ? request_authentication : render(:welcome) unless authenticated?

    @links = Current.user.links.recent.filtered(params[:filter])

    respond_to do |format|
      format.html
      format.json { render json: @links }
    end
  end

  def show
    respond_to do |format|
      format.html
      format.json { render json: @link }
    end
  end

  def new
    @link = Current.user.links.build
  end

  def edit
  end

  def create
    @link = Current.user.links.build(link_params)

    respond_to do |format|
      if @link.save
        format.html { redirect_to @link, notice: "Link was saved to your list." }
        format.json { render json: @link, status: :created, location: @link }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render_errors }
      end
    end
  end

  def update
    respond_to do |format|
      if @link.update(link_params)
        format.html { redirect_to @link, notice: "Link was updated.", status: :see_other }
        format.json { render json: @link }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render_errors }
      end
    end
  end

  def destroy
    respond_to do |format|
      if @link.destroy
        format.html { redirect_to links_path, notice: "Link was removed from your list.", status: :see_other }
        format.json { head :no_content }
      else
        format.html { redirect_to @link, alert: "Link couldn't be removed. Please try again.", status: :see_other }
        format.json { render_errors }
      end
    end
  end

  # Sets the state the button asked for instead of flipping it, so a second click from
  # a stale tab can't undo the first. Back to whichever list or page it was clicked on.
  def toggle_read
    respond_to do |format|
      if @link.update(read: params.expect(:read))
        format.html { redirect_back_or_to @link, notice: @link.read? ? "Marked as read." : "Marked as unread.", status: :see_other }
        format.json { render json: @link }
      else
        format.html { redirect_back_or_to @link, alert: "Link couldn't be updated. Please try again.", status: :see_other }
        format.json { render_errors }
      end
    end
  end

  private

  # Lists are private: someone else's link raises RecordNotFound, as if it didn't exist.
  def set_link
    @link = Current.user.links.find(params.expect(:id))
  end

  def link_params
    expect_form(:link, [ :title, :url, :note ])
  end

  def render_errors
    render json: @link.errors, status: :unprocessable_content
  end
end
