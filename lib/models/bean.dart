class Bean {
  final int? id;
  final String brand;
  final String? name;
  final String country;
  final String? region;
  final String? altitude;
  final String? process;
  final String roastLevel;
  final String roastDate;
  final int isBlend;
  final String? notes;

  Bean ({
    this.id,
    required this.brand,
    this.name,
    required this.country,
    this.region,
    this.altitude,
    this.process,
    required this.roastLevel,
    required this.roastDate,
    required this.isBlend,
    this.notes, 
  });
  
Map<String, dynamic> toMap(){
   return {
    'id': id,
    'brand' : brand,
    'name' : name,
    'country' : country,
    'region' : region,
    'altitude' : altitude,
    'process' : process,
    'roastLevel' : roastLevel,
    'roastDate' : roastDate,
    'isBlend' : isBlend,
    'notes' : notes,
    };
}
factory Bean.fromMap(Map<String, dynamic> map) {
  return Bean(
    id: map['id'] as int?,
    brand: map['brand'] as String,
    name: map['name'] as String?,
    country: map['country'] as String,
    region: map['region'] as String?,
    altitude: map['altitude'] as String?,
    process: map['process'] as String?,
    roastLevel: map['roastLevel'] as String,
    roastDate: map['roastDate'] as String,
    isBlend: map['isBlend'] as int,
    notes: map['notes'] as String?,
  );
}
}