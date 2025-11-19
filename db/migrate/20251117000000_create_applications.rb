class CreateApplications < ActiveRecord::Migration[8.1]
  def change
    create_table :applications, primary_key: :token, id: :string do |t|
      t.string :name, null: false
      t.bigint :chats_count, null: false, default: 0

      t.timestamps
    end

    add_index :applications, :token, unique: true
  end
end

