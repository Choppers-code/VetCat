// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'consulta_response.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$MedicamentoResponse {

 String get nombre; String get dosis; String get frecuencia; String get duracion; String? get indicaciones;
/// Create a copy of MedicamentoResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MedicamentoResponseCopyWith<MedicamentoResponse> get copyWith => _$MedicamentoResponseCopyWithImpl<MedicamentoResponse>(this as MedicamentoResponse, _$identity);

  /// Serializes this MedicamentoResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MedicamentoResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MedicamentoResponse&&(identical(other.nombre, _this.nombre) || other.nombre == _this.nombre)&&(identical(other.dosis, _this.dosis) || other.dosis == _this.dosis)&&(identical(other.frecuencia, _this.frecuencia) || other.frecuencia == _this.frecuencia)&&(identical(other.duracion, _this.duracion) || other.duracion == _this.duracion)&&(identical(other.indicaciones, _this.indicaciones) || other.indicaciones == _this.indicaciones));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MedicamentoResponse;
  return Object.hash(runtimeType,_this.nombre,_this.dosis,_this.frecuencia,_this.duracion,_this.indicaciones);
}

@override
String toString() {
  final _this = this as MedicamentoResponse;
  return 'MedicamentoResponse(nombre: ${_this.nombre}, dosis: ${_this.dosis}, frecuencia: ${_this.frecuencia}, duracion: ${_this.duracion}, indicaciones: ${_this.indicaciones})';
}


}

/// @nodoc
abstract mixin class $MedicamentoResponseCopyWith<$Res>  {
  factory $MedicamentoResponseCopyWith(MedicamentoResponse value, $Res Function(MedicamentoResponse) _then) = _$MedicamentoResponseCopyWithImpl;
@useResult
$Res call({
 String nombre, String dosis, String frecuencia, String duracion, String? indicaciones
});




}
/// @nodoc
class _$MedicamentoResponseCopyWithImpl<$Res>
    implements $MedicamentoResponseCopyWith<$Res> {
  _$MedicamentoResponseCopyWithImpl(this._self, this._then);

  final MedicamentoResponse _self;
  final $Res Function(MedicamentoResponse) _then;

/// Create a copy of MedicamentoResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? nombre = null,Object? dosis = null,Object? frecuencia = null,Object? duracion = null,Object? indicaciones = freezed,}) {
  return _then(MedicamentoResponse(
nombre: null == nombre ? _self.nombre : nombre // ignore: cast_nullable_to_non_nullable
as String,dosis: null == dosis ? _self.dosis : dosis // ignore: cast_nullable_to_non_nullable
as String,frecuencia: null == frecuencia ? _self.frecuencia : frecuencia // ignore: cast_nullable_to_non_nullable
as String,duracion: null == duracion ? _self.duracion : duracion // ignore: cast_nullable_to_non_nullable
as String,indicaciones: freezed == indicaciones ? _self.indicaciones : indicaciones // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [MedicamentoResponse].
extension MedicamentoResponsePatterns on MedicamentoResponse {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MedicamentoResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MedicamentoResponse() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MedicamentoResponse value)  $default,){
final _that = this;
switch (_that) {
case _MedicamentoResponse():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MedicamentoResponse value)?  $default,){
final _that = this;
switch (_that) {
case _MedicamentoResponse() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String nombre,  String dosis,  String frecuencia,  String duracion,  String? indicaciones)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MedicamentoResponse() when $default != null:
return $default(_that.nombre,_that.dosis,_that.frecuencia,_that.duracion,_that.indicaciones);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String nombre,  String dosis,  String frecuencia,  String duracion,  String? indicaciones)  $default,) {final _that = this;
switch (_that) {
case _MedicamentoResponse():
return $default(_that.nombre,_that.dosis,_that.frecuencia,_that.duracion,_that.indicaciones);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String nombre,  String dosis,  String frecuencia,  String duracion,  String? indicaciones)?  $default,) {final _that = this;
switch (_that) {
case _MedicamentoResponse() when $default != null:
return $default(_that.nombre,_that.dosis,_that.frecuencia,_that.duracion,_that.indicaciones);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MedicamentoResponse implements MedicamentoResponse {
  const _MedicamentoResponse({required this.nombre, required this.dosis, required this.frecuencia, required this.duracion, this.indicaciones});
  factory _MedicamentoResponse.fromJson(Map<String, dynamic> json) => _$MedicamentoResponseFromJson(json);

@override final  String nombre;
@override final  String dosis;
@override final  String frecuencia;
@override final  String duracion;
@override final  String? indicaciones;

/// Create a copy of MedicamentoResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MedicamentoResponseCopyWith<_MedicamentoResponse> get copyWith => __$MedicamentoResponseCopyWithImpl<_MedicamentoResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MedicamentoResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MedicamentoResponse&&(identical(other.nombre, nombre) || other.nombre == nombre)&&(identical(other.dosis, dosis) || other.dosis == dosis)&&(identical(other.frecuencia, frecuencia) || other.frecuencia == frecuencia)&&(identical(other.duracion, duracion) || other.duracion == duracion)&&(identical(other.indicaciones, indicaciones) || other.indicaciones == indicaciones));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,nombre,dosis,frecuencia,duracion,indicaciones);
}

@override
String toString() {
    return 'MedicamentoResponse(nombre: $nombre, dosis: $dosis, frecuencia: $frecuencia, duracion: $duracion, indicaciones: $indicaciones)';
}


}

/// @nodoc
abstract mixin class _$MedicamentoResponseCopyWith<$Res> implements $MedicamentoResponseCopyWith<$Res> {
  factory _$MedicamentoResponseCopyWith(_MedicamentoResponse value, $Res Function(_MedicamentoResponse) _then) = __$MedicamentoResponseCopyWithImpl;
@override @useResult
$Res call({
 String nombre, String dosis, String frecuencia, String duracion, String? indicaciones
});




}
/// @nodoc
class __$MedicamentoResponseCopyWithImpl<$Res>
    implements _$MedicamentoResponseCopyWith<$Res> {
  __$MedicamentoResponseCopyWithImpl(this._self, this._then);

  final _MedicamentoResponse _self;
  final $Res Function(_MedicamentoResponse) _then;

/// Create a copy of MedicamentoResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? nombre = null,Object? dosis = null,Object? frecuencia = null,Object? duracion = null,Object? indicaciones = freezed,}) {
  return _then(_MedicamentoResponse(
nombre: null == nombre ? _self.nombre : nombre // ignore: cast_nullable_to_non_nullable
as String,dosis: null == dosis ? _self.dosis : dosis // ignore: cast_nullable_to_non_nullable
as String,frecuencia: null == frecuencia ? _self.frecuencia : frecuencia // ignore: cast_nullable_to_non_nullable
as String,duracion: null == duracion ? _self.duracion : duracion // ignore: cast_nullable_to_non_nullable
as String,indicaciones: freezed == indicaciones ? _self.indicaciones : indicaciones // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$ConsultaVersionResponse {

 int get numero; String? get autorKeycloakId; DateTime? get creadaEn; String? get motivo; double? get pesoKg; double? get temperaturaC; String? get anamnesis; String? get exploracion; List<String> get diagnosticos; List<String> get tratamientos; List<String> get notas; List<MedicamentoResponse> get medicamentos;
/// Create a copy of ConsultaVersionResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultaVersionResponseCopyWith<ConsultaVersionResponse> get copyWith => _$ConsultaVersionResponseCopyWithImpl<ConsultaVersionResponse>(this as ConsultaVersionResponse, _$identity);

  /// Serializes this ConsultaVersionResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ConsultaVersionResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultaVersionResponse&&(identical(other.numero, _this.numero) || other.numero == _this.numero)&&(identical(other.autorKeycloakId, _this.autorKeycloakId) || other.autorKeycloakId == _this.autorKeycloakId)&&(identical(other.creadaEn, _this.creadaEn) || other.creadaEn == _this.creadaEn)&&(identical(other.motivo, _this.motivo) || other.motivo == _this.motivo)&&(identical(other.pesoKg, _this.pesoKg) || other.pesoKg == _this.pesoKg)&&(identical(other.temperaturaC, _this.temperaturaC) || other.temperaturaC == _this.temperaturaC)&&(identical(other.anamnesis, _this.anamnesis) || other.anamnesis == _this.anamnesis)&&(identical(other.exploracion, _this.exploracion) || other.exploracion == _this.exploracion)&&const DeepCollectionEquality().equals(other.diagnosticos, _this.diagnosticos)&&const DeepCollectionEquality().equals(other.tratamientos, _this.tratamientos)&&const DeepCollectionEquality().equals(other.notas, _this.notas)&&const DeepCollectionEquality().equals(other.medicamentos, _this.medicamentos));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ConsultaVersionResponse;
  return Object.hash(runtimeType,_this.numero,_this.autorKeycloakId,_this.creadaEn,_this.motivo,_this.pesoKg,_this.temperaturaC,_this.anamnesis,_this.exploracion,const DeepCollectionEquality().hash(_this.diagnosticos),const DeepCollectionEquality().hash(_this.tratamientos),const DeepCollectionEquality().hash(_this.notas),const DeepCollectionEquality().hash(_this.medicamentos));
}

@override
String toString() {
  final _this = this as ConsultaVersionResponse;
  return 'ConsultaVersionResponse(numero: ${_this.numero}, autorKeycloakId: ${_this.autorKeycloakId}, creadaEn: ${_this.creadaEn}, motivo: ${_this.motivo}, pesoKg: ${_this.pesoKg}, temperaturaC: ${_this.temperaturaC}, anamnesis: ${_this.anamnesis}, exploracion: ${_this.exploracion}, diagnosticos: ${_this.diagnosticos}, tratamientos: ${_this.tratamientos}, notas: ${_this.notas}, medicamentos: ${_this.medicamentos})';
}


}

/// @nodoc
abstract mixin class $ConsultaVersionResponseCopyWith<$Res>  {
  factory $ConsultaVersionResponseCopyWith(ConsultaVersionResponse value, $Res Function(ConsultaVersionResponse) _then) = _$ConsultaVersionResponseCopyWithImpl;
@useResult
$Res call({
 int numero, String? autorKeycloakId, DateTime? creadaEn, String? motivo, double? pesoKg, double? temperaturaC, String? anamnesis, String? exploracion, List<String> diagnosticos, List<String> tratamientos, List<String> notas, List<MedicamentoResponse> medicamentos
});




}
/// @nodoc
class _$ConsultaVersionResponseCopyWithImpl<$Res>
    implements $ConsultaVersionResponseCopyWith<$Res> {
  _$ConsultaVersionResponseCopyWithImpl(this._self, this._then);

  final ConsultaVersionResponse _self;
  final $Res Function(ConsultaVersionResponse) _then;

/// Create a copy of ConsultaVersionResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? numero = null,Object? autorKeycloakId = freezed,Object? creadaEn = freezed,Object? motivo = freezed,Object? pesoKg = freezed,Object? temperaturaC = freezed,Object? anamnesis = freezed,Object? exploracion = freezed,Object? diagnosticos = null,Object? tratamientos = null,Object? notas = null,Object? medicamentos = null,}) {
  return _then(ConsultaVersionResponse(
numero: null == numero ? _self.numero : numero // ignore: cast_nullable_to_non_nullable
as int,autorKeycloakId: freezed == autorKeycloakId ? _self.autorKeycloakId : autorKeycloakId // ignore: cast_nullable_to_non_nullable
as String?,creadaEn: freezed == creadaEn ? _self.creadaEn : creadaEn // ignore: cast_nullable_to_non_nullable
as DateTime?,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,pesoKg: freezed == pesoKg ? _self.pesoKg : pesoKg // ignore: cast_nullable_to_non_nullable
as double?,temperaturaC: freezed == temperaturaC ? _self.temperaturaC : temperaturaC // ignore: cast_nullable_to_non_nullable
as double?,anamnesis: freezed == anamnesis ? _self.anamnesis : anamnesis // ignore: cast_nullable_to_non_nullable
as String?,exploracion: freezed == exploracion ? _self.exploracion : exploracion // ignore: cast_nullable_to_non_nullable
as String?,diagnosticos: null == diagnosticos ? _self.diagnosticos : diagnosticos // ignore: cast_nullable_to_non_nullable
as List<String>,tratamientos: null == tratamientos ? _self.tratamientos : tratamientos // ignore: cast_nullable_to_non_nullable
as List<String>,notas: null == notas ? _self.notas : notas // ignore: cast_nullable_to_non_nullable
as List<String>,medicamentos: null == medicamentos ? _self.medicamentos : medicamentos // ignore: cast_nullable_to_non_nullable
as List<MedicamentoResponse>,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsultaVersionResponse].
extension ConsultaVersionResponsePatterns on ConsultaVersionResponse {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultaVersionResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultaVersionResponse() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultaVersionResponse value)  $default,){
final _that = this;
switch (_that) {
case _ConsultaVersionResponse():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultaVersionResponse value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultaVersionResponse() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int numero,  String? autorKeycloakId,  DateTime? creadaEn,  String? motivo,  double? pesoKg,  double? temperaturaC,  String? anamnesis,  String? exploracion,  List<String> diagnosticos,  List<String> tratamientos,  List<String> notas,  List<MedicamentoResponse> medicamentos)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultaVersionResponse() when $default != null:
return $default(_that.numero,_that.autorKeycloakId,_that.creadaEn,_that.motivo,_that.pesoKg,_that.temperaturaC,_that.anamnesis,_that.exploracion,_that.diagnosticos,_that.tratamientos,_that.notas,_that.medicamentos);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int numero,  String? autorKeycloakId,  DateTime? creadaEn,  String? motivo,  double? pesoKg,  double? temperaturaC,  String? anamnesis,  String? exploracion,  List<String> diagnosticos,  List<String> tratamientos,  List<String> notas,  List<MedicamentoResponse> medicamentos)  $default,) {final _that = this;
switch (_that) {
case _ConsultaVersionResponse():
return $default(_that.numero,_that.autorKeycloakId,_that.creadaEn,_that.motivo,_that.pesoKg,_that.temperaturaC,_that.anamnesis,_that.exploracion,_that.diagnosticos,_that.tratamientos,_that.notas,_that.medicamentos);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int numero,  String? autorKeycloakId,  DateTime? creadaEn,  String? motivo,  double? pesoKg,  double? temperaturaC,  String? anamnesis,  String? exploracion,  List<String> diagnosticos,  List<String> tratamientos,  List<String> notas,  List<MedicamentoResponse> medicamentos)?  $default,) {final _that = this;
switch (_that) {
case _ConsultaVersionResponse() when $default != null:
return $default(_that.numero,_that.autorKeycloakId,_that.creadaEn,_that.motivo,_that.pesoKg,_that.temperaturaC,_that.anamnesis,_that.exploracion,_that.diagnosticos,_that.tratamientos,_that.notas,_that.medicamentos);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultaVersionResponse implements ConsultaVersionResponse {
  const _ConsultaVersionResponse({required this.numero, this.autorKeycloakId, this.creadaEn, this.motivo, this.pesoKg, this.temperaturaC, this.anamnesis, this.exploracion,  List<String> diagnosticos = const <String>[],  List<String> tratamientos = const <String>[],  List<String> notas = const <String>[],  List<MedicamentoResponse> medicamentos = const <MedicamentoResponse>[]}): _diagnosticos = diagnosticos,_tratamientos = tratamientos,_notas = notas,_medicamentos = medicamentos;
  factory _ConsultaVersionResponse.fromJson(Map<String, dynamic> json) => _$ConsultaVersionResponseFromJson(json);

@override final  int numero;
@override final  String? autorKeycloakId;
@override final  DateTime? creadaEn;
@override final  String? motivo;
@override final  double? pesoKg;
@override final  double? temperaturaC;
@override final  String? anamnesis;
@override final  String? exploracion;
 final  List<String> _diagnosticos;
@override@JsonKey() List<String> get diagnosticos {
  if (_diagnosticos is EqualUnmodifiableListView) return _diagnosticos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_diagnosticos);
}

 final  List<String> _tratamientos;
@override@JsonKey() List<String> get tratamientos {
  if (_tratamientos is EqualUnmodifiableListView) return _tratamientos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_tratamientos);
}

 final  List<String> _notas;
@override@JsonKey() List<String> get notas {
  if (_notas is EqualUnmodifiableListView) return _notas;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_notas);
}

 final  List<MedicamentoResponse> _medicamentos;
@override@JsonKey() List<MedicamentoResponse> get medicamentos {
  if (_medicamentos is EqualUnmodifiableListView) return _medicamentos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_medicamentos);
}


/// Create a copy of ConsultaVersionResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultaVersionResponseCopyWith<_ConsultaVersionResponse> get copyWith => __$ConsultaVersionResponseCopyWithImpl<_ConsultaVersionResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultaVersionResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultaVersionResponse&&(identical(other.numero, numero) || other.numero == numero)&&(identical(other.autorKeycloakId, autorKeycloakId) || other.autorKeycloakId == autorKeycloakId)&&(identical(other.creadaEn, creadaEn) || other.creadaEn == creadaEn)&&(identical(other.motivo, motivo) || other.motivo == motivo)&&(identical(other.pesoKg, pesoKg) || other.pesoKg == pesoKg)&&(identical(other.temperaturaC, temperaturaC) || other.temperaturaC == temperaturaC)&&(identical(other.anamnesis, anamnesis) || other.anamnesis == anamnesis)&&(identical(other.exploracion, exploracion) || other.exploracion == exploracion)&&const DeepCollectionEquality().equals(other.diagnosticos, _diagnosticos)&&const DeepCollectionEquality().equals(other.tratamientos, _tratamientos)&&const DeepCollectionEquality().equals(other.notas, _notas)&&const DeepCollectionEquality().equals(other.medicamentos, _medicamentos));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,numero,autorKeycloakId,creadaEn,motivo,pesoKg,temperaturaC,anamnesis,exploracion,const DeepCollectionEquality().hash(_diagnosticos),const DeepCollectionEquality().hash(_tratamientos),const DeepCollectionEquality().hash(_notas),const DeepCollectionEquality().hash(_medicamentos));
}

@override
String toString() {
    return 'ConsultaVersionResponse(numero: $numero, autorKeycloakId: $autorKeycloakId, creadaEn: $creadaEn, motivo: $motivo, pesoKg: $pesoKg, temperaturaC: $temperaturaC, anamnesis: $anamnesis, exploracion: $exploracion, diagnosticos: $diagnosticos, tratamientos: $tratamientos, notas: $notas, medicamentos: $medicamentos)';
}


}

/// @nodoc
abstract mixin class _$ConsultaVersionResponseCopyWith<$Res> implements $ConsultaVersionResponseCopyWith<$Res> {
  factory _$ConsultaVersionResponseCopyWith(_ConsultaVersionResponse value, $Res Function(_ConsultaVersionResponse) _then) = __$ConsultaVersionResponseCopyWithImpl;
@override @useResult
$Res call({
 int numero, String? autorKeycloakId, DateTime? creadaEn, String? motivo, double? pesoKg, double? temperaturaC, String? anamnesis, String? exploracion, List<String> diagnosticos, List<String> tratamientos, List<String> notas, List<MedicamentoResponse> medicamentos
});




}
/// @nodoc
class __$ConsultaVersionResponseCopyWithImpl<$Res>
    implements _$ConsultaVersionResponseCopyWith<$Res> {
  __$ConsultaVersionResponseCopyWithImpl(this._self, this._then);

  final _ConsultaVersionResponse _self;
  final $Res Function(_ConsultaVersionResponse) _then;

/// Create a copy of ConsultaVersionResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? numero = null,Object? autorKeycloakId = freezed,Object? creadaEn = freezed,Object? motivo = freezed,Object? pesoKg = freezed,Object? temperaturaC = freezed,Object? anamnesis = freezed,Object? exploracion = freezed,Object? diagnosticos = null,Object? tratamientos = null,Object? notas = null,Object? medicamentos = null,}) {
  return _then(_ConsultaVersionResponse(
numero: null == numero ? _self.numero : numero // ignore: cast_nullable_to_non_nullable
as int,autorKeycloakId: freezed == autorKeycloakId ? _self.autorKeycloakId : autorKeycloakId // ignore: cast_nullable_to_non_nullable
as String?,creadaEn: freezed == creadaEn ? _self.creadaEn : creadaEn // ignore: cast_nullable_to_non_nullable
as DateTime?,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,pesoKg: freezed == pesoKg ? _self.pesoKg : pesoKg // ignore: cast_nullable_to_non_nullable
as double?,temperaturaC: freezed == temperaturaC ? _self.temperaturaC : temperaturaC // ignore: cast_nullable_to_non_nullable
as double?,anamnesis: freezed == anamnesis ? _self.anamnesis : anamnesis // ignore: cast_nullable_to_non_nullable
as String?,exploracion: freezed == exploracion ? _self.exploracion : exploracion // ignore: cast_nullable_to_non_nullable
as String?,diagnosticos: null == diagnosticos ? _self._diagnosticos : diagnosticos // ignore: cast_nullable_to_non_nullable
as List<String>,tratamientos: null == tratamientos ? _self._tratamientos : tratamientos // ignore: cast_nullable_to_non_nullable
as List<String>,notas: null == notas ? _self._notas : notas // ignore: cast_nullable_to_non_nullable
as List<String>,medicamentos: null == medicamentos ? _self._medicamentos : medicamentos // ignore: cast_nullable_to_non_nullable
as List<MedicamentoResponse>,
  ));
}


}


/// @nodoc
mixin _$ConsultaResponse {

 int get id; int get mascotaId; int? get citaId; EstadoDeConsulta get estado;/// Instantes en UTC; la pantalla los pasa a la hora del dispositivo.
 DateTime get abiertaEn; DateTime? get cerradaEn; ConsultaVersionResponse? get version;
/// Create a copy of ConsultaResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultaResponseCopyWith<ConsultaResponse> get copyWith => _$ConsultaResponseCopyWithImpl<ConsultaResponse>(this as ConsultaResponse, _$identity);

  /// Serializes this ConsultaResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ConsultaResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultaResponse&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.mascotaId, _this.mascotaId) || other.mascotaId == _this.mascotaId)&&(identical(other.citaId, _this.citaId) || other.citaId == _this.citaId)&&(identical(other.estado, _this.estado) || other.estado == _this.estado)&&(identical(other.abiertaEn, _this.abiertaEn) || other.abiertaEn == _this.abiertaEn)&&(identical(other.cerradaEn, _this.cerradaEn) || other.cerradaEn == _this.cerradaEn)&&(identical(other.version, _this.version) || other.version == _this.version));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ConsultaResponse;
  return Object.hash(runtimeType,_this.id,_this.mascotaId,_this.citaId,_this.estado,_this.abiertaEn,_this.cerradaEn,_this.version);
}

@override
String toString() {
  final _this = this as ConsultaResponse;
  return 'ConsultaResponse(id: ${_this.id}, mascotaId: ${_this.mascotaId}, citaId: ${_this.citaId}, estado: ${_this.estado}, abiertaEn: ${_this.abiertaEn}, cerradaEn: ${_this.cerradaEn}, version: ${_this.version})';
}


}

/// @nodoc
abstract mixin class $ConsultaResponseCopyWith<$Res>  {
  factory $ConsultaResponseCopyWith(ConsultaResponse value, $Res Function(ConsultaResponse) _then) = _$ConsultaResponseCopyWithImpl;
@useResult
$Res call({
 int id, int mascotaId, int? citaId, EstadoDeConsulta estado, DateTime abiertaEn, DateTime? cerradaEn, ConsultaVersionResponse? version
});


$ConsultaVersionResponseCopyWith<$Res>? get version;

}
/// @nodoc
class _$ConsultaResponseCopyWithImpl<$Res>
    implements $ConsultaResponseCopyWith<$Res> {
  _$ConsultaResponseCopyWithImpl(this._self, this._then);

  final ConsultaResponse _self;
  final $Res Function(ConsultaResponse) _then;

/// Create a copy of ConsultaResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? mascotaId = null,Object? citaId = freezed,Object? estado = null,Object? abiertaEn = null,Object? cerradaEn = freezed,Object? version = freezed,}) {
  return _then(ConsultaResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,mascotaId: null == mascotaId ? _self.mascotaId : mascotaId // ignore: cast_nullable_to_non_nullable
as int,citaId: freezed == citaId ? _self.citaId : citaId // ignore: cast_nullable_to_non_nullable
as int?,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeConsulta,abiertaEn: null == abiertaEn ? _self.abiertaEn : abiertaEn // ignore: cast_nullable_to_non_nullable
as DateTime,cerradaEn: freezed == cerradaEn ? _self.cerradaEn : cerradaEn // ignore: cast_nullable_to_non_nullable
as DateTime?,version: freezed == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as ConsultaVersionResponse?,
  ));
}
/// Create a copy of ConsultaResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsultaVersionResponseCopyWith<$Res>? get version {
    if (_self.version == null) {
    return null;
  }

  return $ConsultaVersionResponseCopyWith<$Res>(_self.version!, (value) {
    return _then(_self.copyWith(version: value));
  });
}
}


/// Adds pattern-matching-related methods to [ConsultaResponse].
extension ConsultaResponsePatterns on ConsultaResponse {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultaResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultaResponse() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultaResponse value)  $default,){
final _that = this;
switch (_that) {
case _ConsultaResponse():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultaResponse value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultaResponse() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  int mascotaId,  int? citaId,  EstadoDeConsulta estado,  DateTime abiertaEn,  DateTime? cerradaEn,  ConsultaVersionResponse? version)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultaResponse() when $default != null:
return $default(_that.id,_that.mascotaId,_that.citaId,_that.estado,_that.abiertaEn,_that.cerradaEn,_that.version);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  int mascotaId,  int? citaId,  EstadoDeConsulta estado,  DateTime abiertaEn,  DateTime? cerradaEn,  ConsultaVersionResponse? version)  $default,) {final _that = this;
switch (_that) {
case _ConsultaResponse():
return $default(_that.id,_that.mascotaId,_that.citaId,_that.estado,_that.abiertaEn,_that.cerradaEn,_that.version);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  int mascotaId,  int? citaId,  EstadoDeConsulta estado,  DateTime abiertaEn,  DateTime? cerradaEn,  ConsultaVersionResponse? version)?  $default,) {final _that = this;
switch (_that) {
case _ConsultaResponse() when $default != null:
return $default(_that.id,_that.mascotaId,_that.citaId,_that.estado,_that.abiertaEn,_that.cerradaEn,_that.version);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultaResponse implements ConsultaResponse {
  const _ConsultaResponse({required this.id, required this.mascotaId, this.citaId, required this.estado, required this.abiertaEn, this.cerradaEn, this.version});
  factory _ConsultaResponse.fromJson(Map<String, dynamic> json) => _$ConsultaResponseFromJson(json);

@override final  int id;
@override final  int mascotaId;
@override final  int? citaId;
@override final  EstadoDeConsulta estado;
/// Instantes en UTC; la pantalla los pasa a la hora del dispositivo.
@override final  DateTime abiertaEn;
@override final  DateTime? cerradaEn;
@override final  ConsultaVersionResponse? version;

/// Create a copy of ConsultaResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultaResponseCopyWith<_ConsultaResponse> get copyWith => __$ConsultaResponseCopyWithImpl<_ConsultaResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultaResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultaResponse&&(identical(other.id, id) || other.id == id)&&(identical(other.mascotaId, mascotaId) || other.mascotaId == mascotaId)&&(identical(other.citaId, citaId) || other.citaId == citaId)&&(identical(other.estado, estado) || other.estado == estado)&&(identical(other.abiertaEn, abiertaEn) || other.abiertaEn == abiertaEn)&&(identical(other.cerradaEn, cerradaEn) || other.cerradaEn == cerradaEn)&&(identical(other.version, version) || other.version == version));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,mascotaId,citaId,estado,abiertaEn,cerradaEn,version);
}

@override
String toString() {
    return 'ConsultaResponse(id: $id, mascotaId: $mascotaId, citaId: $citaId, estado: $estado, abiertaEn: $abiertaEn, cerradaEn: $cerradaEn, version: $version)';
}


}

/// @nodoc
abstract mixin class _$ConsultaResponseCopyWith<$Res> implements $ConsultaResponseCopyWith<$Res> {
  factory _$ConsultaResponseCopyWith(_ConsultaResponse value, $Res Function(_ConsultaResponse) _then) = __$ConsultaResponseCopyWithImpl;
@override @useResult
$Res call({
 int id, int mascotaId, int? citaId, EstadoDeConsulta estado, DateTime abiertaEn, DateTime? cerradaEn, ConsultaVersionResponse? version
});


@override $ConsultaVersionResponseCopyWith<$Res>? get version;

}
/// @nodoc
class __$ConsultaResponseCopyWithImpl<$Res>
    implements _$ConsultaResponseCopyWith<$Res> {
  __$ConsultaResponseCopyWithImpl(this._self, this._then);

  final _ConsultaResponse _self;
  final $Res Function(_ConsultaResponse) _then;

/// Create a copy of ConsultaResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? mascotaId = null,Object? citaId = freezed,Object? estado = null,Object? abiertaEn = null,Object? cerradaEn = freezed,Object? version = freezed,}) {
  return _then(_ConsultaResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,mascotaId: null == mascotaId ? _self.mascotaId : mascotaId // ignore: cast_nullable_to_non_nullable
as int,citaId: freezed == citaId ? _self.citaId : citaId // ignore: cast_nullable_to_non_nullable
as int?,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeConsulta,abiertaEn: null == abiertaEn ? _self.abiertaEn : abiertaEn // ignore: cast_nullable_to_non_nullable
as DateTime,cerradaEn: freezed == cerradaEn ? _self.cerradaEn : cerradaEn // ignore: cast_nullable_to_non_nullable
as DateTime?,version: freezed == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as ConsultaVersionResponse?,
  ));
}

/// Create a copy of ConsultaResponse
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConsultaVersionResponseCopyWith<$Res>? get version {
    if (_self.version == null) {
    return null;
  }

  return $ConsultaVersionResponseCopyWith<$Res>(_self.version!, (value) {
    return _then(_self.copyWith(version: value));
  });
}
}

// dart format on
