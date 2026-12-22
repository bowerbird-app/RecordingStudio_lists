# frozen_string_literal: true

module RecordingStudioLists
  module ListPageNavHelper
    def list_editable?(list)
      actor = lists_page_actor
      return false if actor.blank? || list.blank?

      RecordingStudioAccessible.authorized?(actor: actor, recording: list, role: :edit)
    end

    def register_index_page_nav!
      register_page_nav(
        RecordingStudio.t("recording_studio.lists.index.new_button"),
        new_list_path,
        role: :primary,
        icon: :plus,
        data: modal_nav_data("push")
      )
    end

    def register_show_page_nav!(list)
      return unless list_editable?(list)

      register_edit_list_page_nav(list)
      register_delete_list_page_nav(list)
    end

    private

    def lists_page_actor
      Current.actor if defined?(Current)
    end

    def register_edit_list_page_nav(list)
      register_page_nav(
        RecordingStudio.t("recording_studio.lists.index.edit"),
        edit_list_path(list),
        role: :secondary,
        icon: :pencil,
        data: modal_nav_data("push")
      )
    end

    def register_delete_list_page_nav(list)
      register_page_nav(
        RecordingStudio.t("recording_studio.lists.show.delete"),
        list_path(list),
        role: :destructive,
        icon: :trash,
        overflow: true,
        data: delete_list_page_nav_data
      )
    end

    def modal_nav_data(mode)
      return unless modal_screen?

      { fp_nav: mode }
    end

    def delete_list_page_nav_data
      data = { turbo_method: :delete }
      data[:fp_nav] = "reset" if modal_screen?
      data
    end
  end
end
