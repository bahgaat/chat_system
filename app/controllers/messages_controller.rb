class MessagesController < ApplicationController
  before_action :set_application
  before_action :set_chat

  def create
    if message_params[:message_data].blank?
      render json: { error: "message_data is required" }, status: :unprocessable_entity
      return
    end

    message_number = MessageService.generate_message_number(@application.token, @chat.chat_number)

    MessageService.enqueue_message_creation(
      application_token: @application.token,
      chat_number: @chat.chat_number,
      message_number: message_number,
      message_data: message_params[:message_data]
    )

    render json: { message_number: message_number }, status: :accepted
  rescue StandardError => e
    Rails.logger.error("Failed to enqueue message: #{e.message}")
    render json: { error: "Unable to process message request" }, status: :service_unavailable
  end

  def index
    messages = @chat.messages.pluck(:message_data, :message_number).map do |message_data, message_number|
      { message_data: message_data, message_number: message_number }
    end
    render json: messages
  end

  def show
    message = find_message
    return if performed?

    render json: {
      message_data: message.message_data,
      message_number: message.message_number
    }
  end

  def update
    message = find_message
    return if performed?

    if message_params[:message_data].blank?
      render json: { error: "message_data is required" }, status: :unprocessable_entity
      return
    end

    if message.update(message_data: message_params[:message_data])
      # Re-index in Elasticsearch after update
      MessageSearchService.index_message(message)
      render json: {
        message_data: message.message_data,
        message_number: message.message_number
      }
    else
      render json: { errors: message.errors.full_messages }, status: :unprocessable_entity
    end
  rescue StandardError => e
    Rails.logger.error("Failed to update message: #{e.message}")
    render json: { error: "Unable to update message" }, status: :service_unavailable
  end

  def search
    search_term = params["text-partial"] || params[:text_partial]
    if search_term.blank?
      render json: { error: "text-partial parameter is required" }, status: :bad_request
      return
    end

    results = MessageSearchService.search(chat_id: @chat.id, text_partial: search_term)
    render json: results
  rescue StandardError => e
    Rails.logger.error("Message search failed: #{e.message}")
    render json: { error: "Search service unavailable" }, status: :service_unavailable
  end

  private

  def set_application
    @application = Application.find_by(token: params[:application_token])
    return if @application.present?

    render json: { error: "Application not found" }, status: :not_found
  end

  def set_chat
    return if performed?

    chat_number = params[:chat_chat_number].to_i
    if chat_number <= 0
      render json: { error: "Invalid chat_number" }, status: :bad_request
      return
    end

    @chat = Chat.find_by(token: @application.token, chat_number: chat_number)
    return if @chat.present?

    render json: { error: "Chat not found" }, status: :not_found
  end

  def find_message
    message_number = params[:message_number].to_i
    if message_number <= 0
      render json: { error: "Invalid message_number" }, status: :bad_request
      return nil
    end

    message = @chat.messages.find_by(message_number: message_number)
    if message.blank?
      render json: { error: "Message not found" }, status: :not_found
      return nil
    end

    message
  end

  def message_params
    params.permit(:message_data)
  end
end
