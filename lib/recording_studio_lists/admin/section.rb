# frozen_string_literal: true

module RecordingStudioLists
  module Admin
    class Section < RecordingStudioAdmin::Section
      key "lists"
      icon :list_bullet
      title "Lists"
      subtitle "Saved collections across the site."
      blast_radius :site

      link :list_activity,
           text: "List activity",
           url: ->(context) { context.admin_screen_path("list_activity") },
           style: :secondary

      widget "widgets.lists.total", view_variant: :compact
      widget "widgets.lists.items_total", view_variant: :compact
      widget "widgets.lists.over_time", view_variant: :compact
      widget "widgets.lists.items_over_time", view_variant: :compact
    end
  end
end
