class Equipment {
  final int? id;
  final String type;
  final String brand;
  final String name;
  final String? notes;
  final int? higherIsFiner; // grinders only: 1 = higher number is finer, 0 = lower is finer, null = app default

Equipment ({ //Constructor
  this.id,
  required this.type,
  required this.brand,
  required this.name,
  this.notes,
  this.higherIsFiner,
});

Map<String, dynamic> toMap() { //dictionary for sqlite
  return {
    'id': id,
    'type' : type,
    'brand' : brand,
    'name' : name,
    'notes' : notes,
    'higherIsFiner' : higherIsFiner,
  };
}

factory Equipment.fromMap(Map<String, dynamic> map) { //reading back from sqlite
  return Equipment(
    id: map['id'] as int?,
    type: map['type'] as String,
    brand: map['brand'] as String,
    name: map['name'] as String,
    notes: map['notes'] as String?,
    higherIsFiner: map['higherIsFiner'] as int?,
  );
}

}