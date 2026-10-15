class Equipment {
  final int? id;
  final String type;
  final String brand;
  final String name;
  final String? notes;

Equipment ({ //Constructor
  this.id,
  required this.type,
  required this.brand,
  required this.name,
  this.notes,
});

Map<String, dynamic> toMap() { //dictionary for sqlite
  return {
    'id': id,
    'type' : type,
    'brand' : brand,
    'name' : name,
    'notes' : notes,
  };
}

factory Equipment.fromMap(Map<String, dynamic> map) { //reading back from sqlite
  return Equipment(
    id: map['id'] as int?,
    type: map['type'] as String,
    brand: map['brand'] as String,
    name: map['name'] as String,
    notes: map['notes'] as String?,
  );
}

}