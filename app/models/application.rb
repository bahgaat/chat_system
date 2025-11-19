class Application < ApplicationRecord
  self.primary_key = "token"

  has_many :chats, foreign_key: :token, primary_key: :token, dependent: :destroy

  validates :name, presence: true
  validates :token, presence: true, uniqueness: true
  validates :chats_count, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  before_validation :ensure_token

  scope :ordered, -> { order(created_at: :desc) }

  private

  def ensure_token
    return if token.present?

    self.token = generate_unique_token
  end

  def generate_unique_token
    loop do
      candidate = SecureRandom.uuid.delete("-")
      break candidate unless Application.exists?(token: candidate)
    end
  end
end

