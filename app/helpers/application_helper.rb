module ApplicationHelper
  # Header link, in ink rather than muted when it points at the current section.
  def nav_link(name, target, active: false, **options)
    current_link name, target, active, [ active ? "nav-link nav-link-active" : "nav-link", options[:class] ]
  end

  # One of the library's All / Unread / Read tabs, keeping the rest of the URL. A nil filter means "All".
  def filter_tab(name, filter)
    active = params[:filter].presence == filter
    current_link name, url_for(filter:), active, active ? "tab tab-active" : "tab"
  end

  # Tells two copies of the same title apart, e.g. "Added 12 November 2026".
  def added_on(book)
    "Added #{book.created_at.strftime("%-d %B %Y")}"
  end

  private

  def current_link(name, target, active, classes)
    link_to name, target, class: classes, aria: { current: ("page" if active) }
  end
end
