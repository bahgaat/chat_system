class ChatsController < ApplicationController
  before_action :set_application
  before_action :set_chat, only: :show

  def create
    chat_number = ChatService.generate_chat_number(@application.token)
    ChatService.enqueue_chat_creation(@application.token, chat_number)

    render json: { chat_number: chat_number }, status: :created
  end

  def index
    chats = Chat.where(token: @application.token)
                .pluck(:token, :chat_number, :messages_count)
                .map do |token, chat_number, messages_count|
      {
        token: token,
        chat_number: chat_number,
        messages_count: messages_count
      }
    end

    render json: chats
  end

  def show
    render json: {
      token: @chat.token,
      chat_number: @chat.chat_number,
      messages_count: @chat.messages_count
    }
  end

  private

  def set_application
    @application = Application.find_by(token: params[:application_token])
    return if @application.present?

    render json: { error: "Application not found" }, status: :not_found
  end

  def set_chat
    chat_number = params[:chat_number].to_i
    if chat_number <= 0
      render json: { error: "Invalid chat_number" }, status: :bad_request
      return
    end

    @chat = Chat.find_by(token: @application.token, chat_number: chat_number)
    return if @chat.present?

    render json: { error: "Chat not found" }, status: :not_found
  end
end

