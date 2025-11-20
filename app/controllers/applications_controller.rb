class ApplicationsController < ApplicationController
  before_action :set_application, only: :show

  def create
    application = Application.new(name: application_params[:client_name])
    if application.save
      render json: serialize_application(application), status: :created
    else
      render json: { errors: application.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def show
    render json: serialize_application(@application)
  end

  def index
    applications = Application.select(:token, :name, :chats_count)
    render json: applications
  end

  private

  def set_application
    @application = Application.find_by(token: params[:token])
    return if @application.present?

    render json: { error: "Application not found" }, status: :not_found
  end

  def application_params
    params.permit(:client_name)
  end

  def serialize_application(application)
    {
      token: application.token,
      name: application.name,
      chats_count: application.chats_count
    }
  end
end
