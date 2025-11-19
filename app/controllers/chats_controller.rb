class ChatsController < ApplicationController
  before_action :set_application

  def create
    chat_number = ChatService.generate_chat_number(@application.token)
    ChatService.enqueue_chat_creation(@application.token, chat_number)

    render json: { chat_number: chat_number }, status: :created
  end

  def index
    chats = Chat.where(token: @application.token)
                .select(:id, :token, :chat_number, :messages_count)

    render json: chats
  end

  private

  def set_application
    @application = Application.find_by(token: params[:application_token])
    return if @application.present?

    render json: { error: "Application not found" }, status: :not_found
  end
end

