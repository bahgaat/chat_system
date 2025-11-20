class CreateMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :messages do |t|
      t.text :message_data, null: false, limit: 4_294_967_295
      t.bigint :message_number, null: false
      t.references :chat, null: false, foreign_key: true

      t.timestamps
    end

    add_index :messages, [ :chat_id, :message_number ], unique: true, name: 'idx_token_message_number'
  end
end
