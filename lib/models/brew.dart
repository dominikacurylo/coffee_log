class Brew{
  final int? id;
  final String method;
  final int? beanId;
  final DateTime? date;
  final String grindSetting;
  final double? coffeeGrams;
  final double? waterGrams;
  final double? waterTemp;
  final String? waterType;
  final int? brewTimeSeconds;
  final double? yieldGrams;
  final String? notes;
  final int withMilk; // 1 for milk drinks (cappuccino, flat white...), rated apart from black coffee

Brew({
  this.id,
  required this.method,
  this.beanId,
  this.date,
  required this.grindSetting,
  this.coffeeGrams,
  this.waterGrams,
  this.waterTemp,
  this.waterType,
  this.brewTimeSeconds,
  this.yieldGrams,
  this.notes,
  this.withMilk = 0,
});

Map<String, dynamic> toMap(){
  return{
  'id' : id,
  'method' : method,
  'beanId' : beanId,
  'date' : date?.toIso8601String(),
  'grindSetting' : grindSetting,
  'coffeeGrams' : coffeeGrams,
  'waterGrams' : waterGrams,
  'waterTemp' : waterTemp,
  'waterType' : waterType,
  'brewTimeSeconds' : brewTimeSeconds,
  'yieldGrams' : yieldGrams,
  'notes' : notes,
  'withMilk' : withMilk,
};
}

factory Brew.fromMap(Map<String, dynamic> map){
  return Brew(
    id : map['id'] as int?,
    method : map['method'] as String,
    beanId : map['beanId'] as int?,
    date: map['date'] != null ? DateTime.tryParse(map['date'] as String) : null,
    grindSetting : map['grindSetting'] as String,
    coffeeGrams: (map['coffeeGrams'] as num?)?.toDouble(),
    waterGrams : (map['waterGrams'] as num?)?.toDouble(), 
    waterTemp : (map['waterTemp'] as num?)?.toDouble(),
    waterType: map['waterType'] as String?,
    brewTimeSeconds : map['brewTimeSeconds'] as int?,
    yieldGrams: (map['yieldGrams'] as num?)?.toDouble(),
    notes : map['notes'] as String?,
    withMilk: (map['withMilk'] as int?) ?? 0,
  );
  }
}