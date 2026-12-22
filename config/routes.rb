# frozen_string_literal: true

RecordingStudioLists::Engine.routes.draw do
  resources :lists, only: %i[index new create show edit update destroy] do
    collection do
      get :add_to_list_menu
      get :add_to_list_modal
    end
    member do
      post :items, action: :add_item
      delete "items/:recording_id", action: :remove_item, as: :item
    end
  end
end
