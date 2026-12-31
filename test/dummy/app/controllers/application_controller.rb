class ApplicationController < ActionController::Base
  helper RecordingStudio::LayoutHelper
  include RecordingStudio::RootSwitchable::ControllerSupport

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  layout :application_layout

  before_action :authenticate_user!, unless: :add_to_list_modal_request?
  before_action :set_current_actor

  private

  def application_layout
    devise_controller? ? "application" : "recording_studio/default_layout"
  end

  def set_current_actor
    Current.actor = current_user
  end

  def add_to_list_modal_request?
    is_a?(RecordingStudioLists::ListsController) && action_name == "add_to_list_modal"
  end
end
