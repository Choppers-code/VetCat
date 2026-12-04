// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'consulta_resumen_response.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$ConsultaResumenResponse {

 int get id; int? get citaId;/// Instante en UTC; la pantalla lo pasa a la hora del dispositivo.
 DateTime get abiertaEn; String? get veterinarioKeycloakId; String? get motivo; String? get diagnostico;
/// Create a copy of ConsultaResumenResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultaResumenResponseCopyWith<ConsultaResumenResponse> get copyWith => _$ConsultaResumenResponseCopyWithImpl<ConsultaResumenResponse>(this as ConsultaResumenResponse, _$identity);

  /// Serializes this ConsultaResumenResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ConsultaResumenResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultaResumenResponse&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.citaId, _this.citaId) || other.citaId == _this.citaId)&&(identical(other.abiertaEn, _this.abiertaEn) || other.abiertaEn == _this.abiertaEn)&&(identical(other.veterinarioKeycloakId, _this.veterinarioKeycloakId) || other.veterinarioKeycloakId == _this.veterinarioKeycloakId)&&(identical(other.motivo, _this.motivo) || other.motivo == _this.motivo)&&(identical(other.diagnostico, _this.diagnostico) || other.diagnostico == _this.diagnostico));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ConsultaResumenResponse;
  return Object.hash(runtimeType,_this.id,_this.citaId,_this.abiertaEn,_this.veterinarioKeycloakId,_this.motivo,_this.diagnostico);
}

@override
String toString() {
  final _this = this as ConsultaResumenResponse;
  return 'ConsultaResumenResponse(id: ${_this.id}, citaId: ${_this.citaId}, abiertaEn: ${_this.abiertaEn}, veterinarioKeycloakId: ${_this.veterinarioKeycloakId}, motivo: ${_this.motivo}, diagnostico: ${_this.diagnostico})';
}


}

/// @nodoc
abstract mixin class $ConsultaResumenResponseCopyWith<$Res>  {
  factory $ConsultaResumenResponseCopyWith(ConsultaResumenResponse value, $Res Function(ConsultaResumenResponse) _then) = _$ConsultaResumenResponseCopyWithImpl;
@useResult
$Res call({
 int id, int? citaId, DateTime abiertaEn, String? veterinarioKeycloakId, String? motivo, String? diagnostico
});




}
/// @nodoc
class _$ConsultaResumenResponseCopyWithImpl<$Res>
    implements $ConsultaResumenResponseCopyWith<$Res> {
  _$ConsultaResumenResponseCopyWithImpl(this._self, this._then);

  final ConsultaResumenResponse _self;
  final $Res Function(ConsultaResumenResponse) _then;

/// Create a copy of ConsultaResumenResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? citaId = freezed,Object? abiertaEn = null,Object? veterinarioKeycloakId = freezed,Object? motivo = freezed,Object? diagnostico = freezed,}) {
  return _then(ConsultaResumenResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,citaId: freezed == citaId ? _self.citaId : citaId // ignore: cast_nullable_to_non_nullable
as int?,abiertaEn: null == abiertaEn ? _self.abiertaEn : abiertaEn // ignore: cast_nullable_to_non_nullable
as DateTime,veterinarioKeycloakId: freezed == veterinarioKeycloakId ? _self.veterinarioKeycloakId : veterinarioKeycloakId // ignore: cast_nullable_to_non_nullable
as String?,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,diagnostico: freezed == diagnostico ? _self.diagnostico : diagnostico // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsultaResumenResponse].
extension ConsultaResumenResponsePatterns on ConsultaResumenResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultaResumenResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultaResumenResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultaResumenResponse value)  $default,){
final _that = this;
switch (_that) {
case _ConsultaResumenResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultaResumenResponse value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultaResumenResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  int? citaId,  DateTime abiertaEn,  String? veterinarioKeycloakId,  String? motivo,  String? diagnostico)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultaResumenResponse() when $default != null:
return $default(_that.id,_that.citaId,_that.abiertaEn,_that.veterinarioKeycloakId,_that.motivo,_that.diagnostico);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  int? citaId,  DateTime abiertaEn,  String? veterinarioKeycloakId,  String? motivo,  String? diagnostico)  $default,) {final _that = this;
switch (_that) {
case _ConsultaResumenResponse():
return $default(_that.id,_that.citaId,_that.abiertaEn,_that.veterinarioKeycloakId,_that.motivo,_that.diagnostico);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  int? citaId,  DateTime abiertaEn,  String? veterinarioKeycloakId,  String? motivo,  String? diagnostico)?  $default,) {final _that = this;
switch (_that) {
case _ConsultaResumenResponse() when $default != null:
return $default(_that.id,_that.citaId,_that.abiertaEn,_that.veterinarioKeycloakId,_that.motivo,_that.diagnostico);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultaResumenResponse implements ConsultaResumenResponse {
  const _ConsultaResumenResponse({required this.id, this.citaId, required this.abiertaEn, this.veterinarioKeycloakId, this.motivo, this.diagnostico});
  factory _ConsultaResumenResponse.fromJson(Map<String, dynamic> json) => _$ConsultaResumenResponseFromJson(json);

@override final  int id;
@override final  int? citaId;
/// Instante en UTC; la pantalla lo pasa a la hora del dispositivo.
@override final  DateTime abiertaEn;
@override final  String? veterinarioKeycloakId;
@override final  String? motivo;
@override final  String? diagnostico;

/// Create a copy of ConsultaResumenResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultaResumenResponseCopyWith<_ConsultaResumenResponse> get copyWith => __$ConsultaResumenResponseCopyWithImpl<_ConsultaResumenResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultaResumenResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultaResumenResponse&&(identical(other.id, id) || other.id == id)&&(identical(other.citaId, citaId) || other.citaId == citaId)&&(identical(other.abiertaEn, abiertaEn) || other.abiertaEn == abiertaEn)&&(identical(other.veterinarioKeycloakId, veterinarioKeycloakId) || other.veterinarioKeycloakId == veterinarioKeycloakId)&&(identical(other.motivo, motivo) || other.motivo == motivo)&&(identical(other.diagnostico, diagnostico) || other.diagnostico == diagnostico));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,citaId,abiertaEn,veterinarioKeycloakId,motivo,diagnostico);
}

@override
String toString() {
    return 'ConsultaResumenResponse(id: $id, citaId: $citaId, abiertaEn: $abiertaEn, veterinarioKeycloakId: $veterinarioKeycloakId, motivo: $motivo, diagnostico: $diagnostico)';
}


}

/// @nodoc
abstract mixin class _$ConsultaResumenResponseCopyWith<$Res> implements $ConsultaResumenResponseCopyWith<$Res> {
  factory _$ConsultaResumenResponseCopyWith(_ConsultaResumenResponse value, $Res Function(_ConsultaResumenResponse) _then) = __$ConsultaResumenResponseCopyWithImpl;
@override @useResult
$Res call({
 int id, int? citaId, DateTime abiertaEn, String? veterinarioKeycloakId, String? motivo, String? diagnostico
});




}
/// @nodoc
class __$ConsultaResumenResponseCopyWithImpl<$Res>
    implements _$ConsultaResumenResponseCopyWith<$Res> {
  __$ConsultaResumenResponseCopyWithImpl(this._self, this._then);

  final _ConsultaResumenResponse _self;
  final $Res Function(_ConsultaResumenResponse) _then;

/// Create a copy of ConsultaResumenResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? citaId = freezed,Object? abiertaEn = null,Object? veterinarioKeycloakId = freezed,Object? motivo = freezed,Object? diagnostico = freezed,}) {
  return _then(_ConsultaResumenResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,citaId: freezed == citaId ? _self.citaId : citaId // ignore: cast_nullable_to_non_nullable
as int?,abiertaEn: null == abiertaEn ? _self.abiertaEn : abiertaEn // ignore: cast_nullable_to_non_nullable
as DateTime,veterinarioKeycloakId: freezed == veterinarioKeycloakId ? _self.veterinarioKeycloakId : veterinarioKeycloakId // ignore: cast_nullable_to_non_nullable
as String?,motivo: freezed == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String?,diagnostico: freezed == diagnostico ? _self.diagnostico : diagnostico // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$ConsultaEscrituraResponse {

 int get id; EstadoDeConsulta get estado; int? get numeroVersion;
/// Create a copy of ConsultaEscrituraResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ConsultaEscrituraResponseCopyWith<ConsultaEscrituraResponse> get copyWith => _$ConsultaEscrituraResponseCopyWithImpl<ConsultaEscrituraResponse>(this as ConsultaEscrituraResponse, _$identity);

  /// Serializes this ConsultaEscrituraResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ConsultaEscrituraResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ConsultaEscrituraResponse&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.estado, _this.estado) || other.estado == _this.estado)&&(identical(other.numeroVersion, _this.numeroVersion) || other.numeroVersion == _this.numeroVersion));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ConsultaEscrituraResponse;
  return Object.hash(runtimeType,_this.id,_this.estado,_this.numeroVersion);
}

@override
String toString() {
  final _this = this as ConsultaEscrituraResponse;
  return 'ConsultaEscrituraResponse(id: ${_this.id}, estado: ${_this.estado}, numeroVersion: ${_this.numeroVersion})';
}


}

/// @nodoc
abstract mixin class $ConsultaEscrituraResponseCopyWith<$Res>  {
  factory $ConsultaEscrituraResponseCopyWith(ConsultaEscrituraResponse value, $Res Function(ConsultaEscrituraResponse) _then) = _$ConsultaEscrituraResponseCopyWithImpl;
@useResult
$Res call({
 int id, EstadoDeConsulta estado, int? numeroVersion
});




}
/// @nodoc
class _$ConsultaEscrituraResponseCopyWithImpl<$Res>
    implements $ConsultaEscrituraResponseCopyWith<$Res> {
  _$ConsultaEscrituraResponseCopyWithImpl(this._self, this._then);

  final ConsultaEscrituraResponse _self;
  final $Res Function(ConsultaEscrituraResponse) _then;

/// Create a copy of ConsultaEscrituraResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? estado = null,Object? numeroVersion = freezed,}) {
  return _then(ConsultaEscrituraResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeConsulta,numeroVersion: freezed == numeroVersion ? _self.numeroVersion : numeroVersion // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [ConsultaEscrituraResponse].
extension ConsultaEscrituraResponsePatterns on ConsultaEscrituraResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ConsultaEscrituraResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ConsultaEscrituraResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ConsultaEscrituraResponse value)  $default,){
final _that = this;
switch (_that) {
case _ConsultaEscrituraResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ConsultaEscrituraResponse value)?  $default,){
final _that = this;
switch (_that) {
case _ConsultaEscrituraResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  EstadoDeConsulta estado,  int? numeroVersion)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ConsultaEscrituraResponse() when $default != null:
return $default(_that.id,_that.estado,_that.numeroVersion);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  EstadoDeConsulta estado,  int? numeroVersion)  $default,) {final _that = this;
switch (_that) {
case _ConsultaEscrituraResponse():
return $default(_that.id,_that.estado,_that.numeroVersion);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  EstadoDeConsulta estado,  int? numeroVersion)?  $default,) {final _that = this;
switch (_that) {
case _ConsultaEscrituraResponse() when $default != null:
return $default(_that.id,_that.estado,_that.numeroVersion);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ConsultaEscrituraResponse implements ConsultaEscrituraResponse {
  const _ConsultaEscrituraResponse({required this.id, required this.estado, this.numeroVersion});
  factory _ConsultaEscrituraResponse.fromJson(Map<String, dynamic> json) => _$ConsultaEscrituraResponseFromJson(json);

@override final  int id;
@override final  EstadoDeConsulta estado;
@override final  int? numeroVersion;

/// Create a copy of ConsultaEscrituraResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ConsultaEscrituraResponseCopyWith<_ConsultaEscrituraResponse> get copyWith => __$ConsultaEscrituraResponseCopyWithImpl<_ConsultaEscrituraResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ConsultaEscrituraResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ConsultaEscrituraResponse&&(identical(other.id, id) || other.id == id)&&(identical(other.estado, estado) || other.estado == estado)&&(identical(other.numeroVersion, numeroVersion) || other.numeroVersion == numeroVersion));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,estado,numeroVersion);
}

@override
String toString() {
    return 'ConsultaEscrituraResponse(id: $id, estado: $estado, numeroVersion: $numeroVersion)';
}


}

/// @nodoc
abstract mixin class _$ConsultaEscrituraResponseCopyWith<$Res> implements $ConsultaEscrituraResponseCopyWith<$Res> {
  factory _$ConsultaEscrituraResponseCopyWith(_ConsultaEscrituraResponse value, $Res Function(_ConsultaEscrituraResponse) _then) = __$ConsultaEscrituraResponseCopyWithImpl;
@override @useResult
$Res call({
 int id, EstadoDeConsulta estado, int? numeroVersion
});




}
/// @nodoc
class __$ConsultaEscrituraResponseCopyWithImpl<$Res>
    implements _$ConsultaEscrituraResponseCopyWith<$Res> {
  __$ConsultaEscrituraResponseCopyWithImpl(this._self, this._then);

  final _ConsultaEscrituraResponse _self;
  final $Res Function(_ConsultaEscrituraResponse) _then;

/// Create a copy of ConsultaEscrituraResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? estado = null,Object? numeroVersion = freezed,}) {
  return _then(_ConsultaEscrituraResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeConsulta,numeroVersion: freezed == numeroVersion ? _self.numeroVersion : numeroVersion // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}

// dart format on
