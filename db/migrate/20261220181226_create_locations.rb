class CreateLocations < ActiveRecord::Migration[8.1]
  def change
    create_table :locations do |t|
      t.string :name, null: false

      t.timestamps

      t.index "lower(name)", unique: true, name: "index_locations_on_lower_name"
    end
  end
end
