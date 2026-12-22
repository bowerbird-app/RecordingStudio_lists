# frozen_string_literal: true

module RecordingStudioLists
  module ListPageNavHelper
    def list_editable?(list)
      actor = lists_page_actor
      return false if actor.blank? || list.blank?

      RecordingStudioAccessible.authorized?(actor: actor, recording: list, role: :edit)
    end

    def register_index_page_nav!
      return unless modal_screen?

      register_page_nav(
        RecordingStudio.t("recording_studio.lists.index.new_button"),
        new_list_path,
        role: :primary,
        icon: "plus",
        data: { fp_nav: "push" }
      )
    end

    def register_show_page_nav!(list)
      return unless modal_screen? && list_editable?(list)

      register_edit_list_page_nav(list)
      register_delete_list_page_nav(list)
    end

    def index_page_nav_actions
      lambda do |nav|
        nav.with_action(**new_list_dialog_action)
      end
    end

    def show_page_nav_actions(list)
      return unless list_editable?(list)

      lambda do |nav|
        nav.with_action(**edit_list_page_nav_action(list))
        nav.with_action(**delete_list_page_nav_action(list))
      end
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
        icon: "pencil",
        data: { fp_nav: "push" }
      )
    end

    def register_delete_list_page_nav(list)
      register_page_nav(component: delete_list_page_nav_button(list), role: :destructive)
    end

    def new_list_dialog_action
      {
        text: RecordingStudio.t("recording_studio.lists.index.new_button"),
        icon: "plus",
        type: "button",
        data: {
          modal_id: new_list_modal_id,
          modal_title: RecordingStudio.t("recording_studio.lists.new.title")
        }
      }
    end

    def edit_list_page_nav_action(list)
      {
        text: RecordingStudio.t("recording_studio.lists.index.edit"),
        icon: "pencil",
        href: edit_list_path(list)
      }
    end

    def delete_list_page_nav_action(list)
      {
        text: RecordingStudio.t("recording_studio.lists.show.delete"),
        icon: "trash",
        url: list_path(list),
        method: :delete
      }
    end

    def delete_list_page_nav_button(list)
      FlatPack::Button::Component.new(
        text: RecordingStudio.t("recording_studio.lists.show.delete"),
        icon: "trash",
        url: list_path(list),
        method: :delete,
        style: :danger,
        size: :sm,
        data: { fp_nav: "reset" }
      )
    end
  end
end
