// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'cita_response.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CitaResponse {

 int get id; int get mascotaId; int get veterinarioId; TipoDeCita get tipo; int? get consultorioId;/// Dirección de la visita cuando [tipo] es domicilio.
 String? get direccion;@InstanteEnHoraLocal() DateTime get inicio;@InstanteEnHoraLocal() DateTime get fin; EstadoDeCita get estado; String? get motivo; String? get mascotaNombre; String? get propietarioNombre; String? get consultorioNombre; String? get veterinarioNombre;/// Identidad del veterinario; viene cuando el endpoint resuelve la agenda.
/// Sirve para saber si la cita es del usuario, no para autorizar nada.
 String? get veterinarioKeycloakId;
/// Create a copy of CitaResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CitaResponseCopyWith<CitaResponse> get copyWith => _$CitaResponseCopyWithImpl<CitaResponse>(this as CitaResponse, _$identity);

  /// Serializes this CitaResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as CitaResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CitaResponse&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.mascotaId, _this.mascotaId) || other.mascotaId == _this.mascotaId)&&(identical(other.veterinarioId, _this.veterinarioId) || other.veterinarioId == _this.veterinarioId)&&(identical(other.tipo, _this.tipo) || other.tipo == _this.tipo)&&(identical(other.consultorioId, _this.consultorioId) || other.consultorioId == _this.consultorioId)&&(identical(other.direccion, _this.direccion) || other.direccion == _this.direccion)&&(identical(other.inicio, _this.inicio) || other.inicio == _this.inicio)&&(identical(other.fin, _this.fin) || other.fin == _this.fin)&&(identical(other.estado, _this.estado) || other.estado == _this.estado)&&(identical(other.motivo, _this.motivo) || other.motivo == _this.motivo)&&(identical(other.mascotaNombre, _this.mascotaNombre) || other.mascotaNombre == _this.mascotaNombre)&&(identical(other.propietarioNombre, _this.propietarioNombre) || other.propietarioNombre == _this.propietarioNombre)&&(identical(other.consultorioNombre, _this.consultorioNombre) || other.consultorioNombre == _this.consultorioNombre)&&(identical(other.veterinarioNombre, _this.veterinarioNombre) || other.veterinarioNombre == _this.veterinarioNombre)&&(identical(other.veterinarioKeycloakId, _this.veterinarioKeycloakId) || other.veterinarioKeycloakId == _this.veterinarioKeycloakId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as CitaResponse;
  return Object.hash(runtimeType,_this.id,_this.mascotaId,_this.veterinarioId,_this.tipo,_this.consultorioId,_this.direccion,_this.inicio,_this.fin,_this.estado,_this.motivo,_this.mascotaNombre,_this.propietarioNombre,_this.consultorioNombre,_this.veterinarioNombre,_this.veterinarioKeycloakId);
}

@override
String toString() {
  final _this = this as CitaResponse;
  return 'CitaResponse(id: ${_this.id}, mascotaId: ${_this.mascotaId}, veterinarioId: ${_this.veterinarioId}, tipo: ${_this.tipo}, consultorioId: ${_this.consultorioId}, direccion: ${_this.direccion}, inicio: ${_this.inicio}, fin: ${_this.fin}, estado: ${_this.estado}, motivo: ${_this.motivo}, mascotaNombre: ${_this.mascotaNombre}, propietarioNombre: ${_this.propietarioNombre}, consultorioNombre: ${_this.consultorioNombre}, veterinarioNombre: ${_this.veterinarioNombre}, veterinarioKeycloakId: ${_this.veterinarioKeycloakId})';
}


}

/// @nodoc
abstract mixin class $CitaResponseCopyWith<$Res>  {
  factory $CitaResponseCopyWith(CitaResponse value, $Res Function(CitaResponse) _then) = _$CitaResponseCopyWithImpl;
@useResult
$Res call({
 int id, int mascotaId, int veterinarioId, TipoDeCita tipo, int? consultorioId, String? direccion,@InstanteEnHoraLocal() DateTime inicio,@InstanteEnHoraLocal() DateTime fin, EstadoDeCita estado, String? motivo, String? mascotaNombre, String? propietarioNombre, String? consultorioNombre, String? veterinarioNombre, String? veterinarioKeycloakId
});




}
/// @nodoc
class _$CitaResponseCopyWithImpl<$Res>
    implements $CitaResponseCopyWith<$Res> {
  _$CitaResponseCopyWithImpl(this._self, this._then);

  final CitaResponse _self;
  final $Res Function(CitaResponse) _then;

/// Create a copy of CitaResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? mascotaId = null,Object? veterinarioId = null,Object? tipo = null,Object? consultorioId = freezed,Object? direccion = freezed,Object? inicio = null,Object? fin = null,Object? estado = null,Object? motivo = freezed,Object? mascotaNombre = freezed,Object? propietarioNombre = freezed,Object? consultorioNombre = freezed,Object? veterinarioNombre = freezed,Object? veterinarioKeycloakId = freezed,}) {
  return _then(CitaResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,mascotaId: null == mascotaId ? _self.mascotaId : mascotaId // ignore: cast_nullable_to_non_nullable
as int,veterinarioId: null == veterinarioId ? _self.veterinarioId : veterinarioId // ignore: cast_nullable_to_non_nullable
as int,tipo: null == tipo ? _self.tipo : tipo // ignore: cast_nullable_to_non_nullable
as TipoDeCita,consultorioId: freezed == consultorioId ? _self.consultorioId : consultorioId // ignore: cast_nullable_to_non_nullable
as int?,direccion: freezed == direccion ? _self.direccion : direccion // ignore: cast_nullable_to_non_nullable
as String?,inicio: null == inicio ? _self.inicio : inicio // ignore: cast_nullable_to_non_nullable
as DateTime,fin: null == fin ? _self.fin : fin // ignore: cast_nullable_to_non_nullable
as DateTime,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeCita,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,mascotaNombre: freezed == mascotaNombre ? _self.mascotaNombre : mascotaNombre // ignore: cast_nullable_to_non_nullable
as String?,propietarioNombre: freezed == propietarioNombre ? _self.propietarioNombre : propietarioNombre // ignore: cast_nullable_to_non_nullable
as String?,consultorioNombre: freezed == consultorioNombre ? _self.consultorioNombre : consultorioNombre // ignore: cast_nullable_to_non_nullable
as String?,veterinarioNombre: freezed == veterinarioNombre ? _self.veterinarioNombre : veterinarioNombre // ignore: cast_nullable_to_non_nullable
as String?,veterinarioKeycloakId: freezed == veterinarioKeycloakId ? _self.veterinarioKeycloakId : veterinarioKeycloakId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [CitaResponse].
extension CitaResponsePatterns on CitaResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CitaResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CitaResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CitaResponse value)  $default,){
final _that = this;
switch (_that) {
case _CitaResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CitaResponse value)?  $default,){
final _that = this;
switch (_that) {
case _CitaResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  int mascotaId,  int veterinarioId,  TipoDeCita tipo,  int? consultorioId,  String? direccion, @InstanteEnHoraLocal()  DateTime inicio, @InstanteEnHoraLocal()  DateTime fin,  EstadoDeCita estado,  String? motivo,  String? mascotaNombre,  String? propietarioNombre,  String? consultorioNombre,  String? veterinarioNombre,  String? veterinarioKeycloakId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CitaResponse() when $default != null:
return $default(_that.id,_that.mascotaId,_that.veterinarioId,_that.tipo,_that.consultorioId,_that.direccion,_that.inicio,_that.fin,_that.estado,_that.motivo,_that.mascotaNombre,_that.propietarioNombre,_that.consultorioNombre,_that.veterinarioNombre,_that.veterinarioKeycloakId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  int mascotaId,  int veterinarioId,  TipoDeCita tipo,  int? consultorioId,  String? direccion, @InstanteEnHoraLocal()  DateTime inicio, @InstanteEnHoraLocal()  DateTime fin,  EstadoDeCita estado,  String? motivo,  String? mascotaNombre,  String? propietarioNombre,  String? consultorioNombre,  String? veterinarioNombre,  String? veterinarioKeycloakId)  $default,) {final _that = this;
switch (_that) {
case _CitaResponse():
return $default(_that.id,_that.mascotaId,_that.veterinarioId,_that.tipo,_that.consultorioId,_that.direccion,_that.inicio,_that.fin,_that.estado,_that.motivo,_that.mascotaNombre,_that.propietarioNombre,_that.consultorioNombre,_that.veterinarioNombre,_that.veterinarioKeycloakId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  int mascotaId,  int veterinarioId,  TipoDeCita tipo,  int? consultorioId,  String? direccion, @InstanteEnHoraLocal()  DateTime inicio, @InstanteEnHoraLocal()  DateTime fin,  EstadoDeCita estado,  String? motivo,  String? mascotaNombre,  String? propietarioNombre,  String? consultorioNombre,  String? veterinarioNombre,  String? veterinarioKeycloakId)?  $default,) {final _that = this;
switch (_that) {
case _CitaResponse() when $default != null:
return $default(_that.id,_that.mascotaId,_that.veterinarioId,_that.tipo,_that.consultorioId,_that.direccion,_that.inicio,_that.fin,_that.estado,_that.motivo,_that.mascotaNombre,_that.propietarioNombre,_that.consultorioNombre,_that.veterinarioNombre,_that.veterinarioKeycloakId);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CitaResponse implements CitaResponse {
  const _CitaResponse({required this.id, required this.mascotaId, required this.veterinarioId, required this.tipo, this.consultorioId, this.direccion, @InstanteEnHoraLocal() required this.inicio, @InstanteEnHoraLocal() required this.fin, required this.estado, this.motivo, this.mascotaNombre, this.propietarioNombre, this.consultorioNombre, this.veterinarioNombre, this.veterinarioKeycloakId});
  factory _CitaResponse.fromJson(Map<String, dynamic> json) => _$CitaResponseFromJson(json);

@override final  int id;
@override final  int mascotaId;
@override final  int veterinarioId;
@override final  TipoDeCita tipo;
@override final  int? consultorioId;
/// Dirección de la visita cuando [tipo] es domicilio.
@override final  String? direccion;
@override@InstanteEnHoraLocal() final  DateTime inicio;
@override@InstanteEnHoraLocal() final  DateTime fin;
@override final  EstadoDeCita estado;
@override final  String? motivo;
@override final  String? mascotaNombre;
@override final  String? propietarioNombre;
@override final  String? consultorioNombre;
@override final  String? veterinarioNombre;
/// Identidad del veterinario; viene cuando el endpoint resuelve la agenda.
/// Sirve para saber si la cita es del usuario, no para autorizar nada.
@override final  String? veterinarioKeycloakId;

/// Create a copy of CitaResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CitaResponseCopyWith<_CitaResponse> get copyWith => __$CitaResponseCopyWithImpl<_CitaResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CitaResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _CitaResponse&&(identical(other.id, id) || other.id == id)&&(identical(other.mascotaId, mascotaId) || other.mascotaId == mascotaId)&&(identical(other.veterinarioId, veterinarioId) || other.veterinarioId == veterinarioId)&&(identical(other.tipo, tipo) || other.tipo == tipo)&&(identical(other.consultorioId, consultorioId) || other.consultorioId == consultorioId)&&(identical(other.direccion, direccion) || other.direccion == direccion)&&(identical(other.inicio, inicio) || other.inicio == inicio)&&(identical(other.fin, fin) || other.fin == fin)&&(identical(other.estado, estado) || other.estado == estado)&&(identical(other.motivo, motivo) || other.motivo == motivo)&&(identical(other.mascotaNombre, mascotaNombre) || other.mascotaNombre == mascotaNombre)&&(identical(other.propietarioNombre, propietarioNombre) || other.propietarioNombre == propietarioNombre)&&(identical(other.consultorioNombre, consultorioNombre) || other.consultorioNombre == consultorioNombre)&&(identical(other.veterinarioNombre, veterinarioNombre) || other.veterinarioNombre == veterinarioNombre)&&(identical(other.veterinarioKeycloakId, veterinarioKeycloakId) || other.veterinarioKeycloakId == veterinarioKeycloakId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,mascotaId,veterinarioId,tipo,consultorioId,direccion,inicio,fin,estado,motivo,mascotaNombre,propietarioNombre,consultorioNombre,veterinarioNombre,veterinarioKeycloakId);
}

@override
String toString() {
    return 'CitaResponse(id: $id, mascotaId: $mascotaId, veterinarioId: $veterinarioId, tipo: $tipo, consultorioId: $consultorioId, direccion: $direccion, inicio: $inicio, fin: $fin, estado: $estado, motivo: $motivo, mascotaNombre: $mascotaNombre, propietarioNombre: $propietarioNombre, consultorioNombre: $consultorioNombre, veterinarioNombre: $veterinarioNombre, veterinarioKeycloakId: $veterinarioKeycloakId)';
}


}

/// @nodoc
abstract mixin class _$CitaResponseCopyWith<$Res> implements $CitaResponseCopyWith<$Res> {
  factory _$CitaResponseCopyWith(_CitaResponse value, $Res Function(_CitaResponse) _then) = __$CitaResponseCopyWithImpl;
@override @useResult
$Res call({
 int id, int mascotaId, int veterinarioId, TipoDeCita tipo, int? consultorioId, String? direccion,@InstanteEnHoraLocal() DateTime inicio,@InstanteEnHoraLocal() DateTime fin, EstadoDeCita estado, String? motivo, String? mascotaNombre, String? propietarioNombre, String? consultorioNombre, String? veterinarioNombre, String? veterinarioKeycloakId
});




}
/// @nodoc
class __$CitaResponseCopyWithImpl<$Res>
    implements _$CitaResponseCopyWith<$Res> {
  __$CitaResponseCopyWithImpl(this._self, this._then);

  final _CitaResponse _self;
  final $Res Function(_CitaResponse) _then;

/// Create a copy of CitaResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? mascotaId = null,Object? veterinarioId = null,Object? tipo = null,Object? consultorioId = freezed,Object? direccion = freezed,Object? inicio = null,Object? fin = null,Object? estado = null,Object? motivo = freezed,Object? mascotaNombre = freezed,Object? propietarioNombre = freezed,Object? consultorioNombre = freezed,Object? veterinarioNombre = freezed,Object? veterinarioKeycloakId = freezed,}) {
  return _then(_CitaResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,mascotaId: null == mascotaId ? _self.mascotaId : mascotaId // ignore: cast_nullable_to_non_nullable
as int,veterinarioId: null == veterinarioId ? _self.veterinarioId : veterinarioId // ignore: cast_nullable_to_non_nullable
as int,tipo: null == tipo ? _self.tipo : tipo // ignore: cast_nullable_to_non_nullable
as TipoDeCita,consultorioId: freezed == consultorioId ? _self.consultorioId : consultorioId // ignore: cast_nullable_to_non_nullable
as int?,direccion: freezed == direccion ? _self.direccion : direccion // ignore: cast_nullable_to_non_nullable
as String?,inicio: null == inicio ? _self.inicio : inicio // ignore: cast_nullable_to_non_nullable
as DateTime,fin: null == fin ? _self.fin : fin // ignore: cast_nullable_to_non_nullable
as DateTime,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeCita,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,mascotaNombre: freezed == mascotaNombre ? _self.mascotaNombre : mascotaNombre // ignore: cast_nullable_to_non_nullable
as String?,propietarioNombre: freezed == propietarioNombre ? _self.propietarioNombre : propietarioNombre // ignore: cast_nullable_to_non_nullable
as String?,consultorioNombre: freezed == consultorioNombre ? _self.consultorioNombre : consultorioNombre // ignore: cast_nullable_to_non_nullable
as String?,veterinarioNombre: freezed == veterinarioNombre ? _self.veterinarioNombre : veterinarioNombre // ignore: cast_nullable_to_non_nullable
as String?,veterinarioKeycloakId: freezed == veterinarioKeycloakId ? _self.veterinarioKeycloakId : veterinarioKeycloakId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
