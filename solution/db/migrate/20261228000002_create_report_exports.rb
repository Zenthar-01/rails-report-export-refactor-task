class CreateReportExports < ActiveRecord::Migration[7.1]
  def change
    create_table :report_exports do |t|
      t.references :user, null: false, foreign_key: true
      t.string :status, null: false, default: "pending" # pending/processing/completed/failed
      t.text :csv_content
      t.string :error_message
      t.timestamps
    end
  end
end
