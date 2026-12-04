// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'solicitud_cancelacion_response.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$SolicitudCancelacionResponse {

 int get id; int get citaId; EstadoDeSolicitud get estado; String get motivo;
/// Create a copy of SolicitudCancelacionResponse
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SolicitudCancelacionResponseCopyWith<SolicitudCancelacionResponse> get copyWith => _$SolicitudCancelacionResponseCopyWithImpl<SolicitudCancelacionResponse>(this as SolicitudCancelacionResponse, _$identity);

  /// Serializes this SolicitudCancelacionResponse to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SolicitudCancelacionResponse;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SolicitudCancelacionResponse&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.citaId, _this.citaId) || other.citaId == _this.citaId)&&(identical(other.estado, _this.estado) || other.estado == _this.estado)&&(identical(other.motivo, _this.motivo) || other.motivo == _this.motivo));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SolicitudCancelacionResponse;
  return Object.hash(runtimeType,_this.id,_this.citaId,_this.estado,_this.motivo);
}

@override
String toString() {
  final _this = this as SolicitudCancelacionResponse;
  return 'SolicitudCancelacionResponse(id: ${_this.id}, citaId: ${_this.citaId}, estado: ${_this.estado}, motivo: ${_this.motivo})';
}


}

/// @nodoc
abstract mixin class $SolicitudCancelacionResponseCopyWith<$Res>  {
  factory $SolicitudCancelacionResponseCopyWith(SolicitudCancelacionResponse value, $Res Function(SolicitudCancelacionResponse) _then) = _$SolicitudCancelacionResponseCopyWithImpl;
@useResult
$Res call({
 int id, int citaId, EstadoDeSolicitud estado, String motivo
});




}
/// @nodoc
class _$SolicitudCancelacionResponseCopyWithImpl<$Res>
    implements $SolicitudCancelacionResponseCopyWith<$Res> {
  _$SolicitudCancelacionResponseCopyWithImpl(this._self, this._then);

  final SolicitudCancelacionResponse _self;
  final $Res Function(SolicitudCancelacionResponse) _then;

/// Create a copy of SolicitudCancelacionResponse
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? citaId = null,Object? estado = null,Object? motivo = null,}) {
  return _then(SolicitudCancelacionResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,citaId: null == citaId ? _self.citaId : citaId // ignore: cast_nullable_to_non_nullable
as int,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeSolicitud,motivo: null == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [SolicitudCancelacionResponse].
extension SolicitudCancelacionResponsePatterns on SolicitudCancelacionResponse {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SolicitudCancelacionResponse value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SolicitudCancelacionResponse() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SolicitudCancelacionResponse value)  $default,){
final _that = this;
switch (_that) {
case _SolicitudCancelacionResponse():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SolicitudCancelacionResponse value)?  $default,){
final _that = this;
switch (_that) {
case _SolicitudCancelacionResponse() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  int citaId,  EstadoDeSolicitud estado,  String motivo)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SolicitudCancelacionResponse() when $default != null:
return $default(_that.id,_that.citaId,_that.estado,_that.motivo);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  int citaId,  EstadoDeSolicitud estado,  String motivo)  $default,) {final _that = this;
switch (_that) {
case _SolicitudCancelacionResponse():
return $default(_that.id,_that.citaId,_that.estado,_that.motivo);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  int citaId,  EstadoDeSolicitud estado,  String motivo)?  $default,) {final _that = this;
switch (_that) {
case _SolicitudCancelacionResponse() when $default != null:
return $default(_that.id,_that.citaId,_that.estado,_that.motivo);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SolicitudCancelacionResponse implements SolicitudCancelacionResponse {
  const _SolicitudCancelacionResponse({required this.id, required this.citaId, required this.estado, required this.motivo});
  factory _SolicitudCancelacionResponse.fromJson(Map<String, dynamic> json) => _$SolicitudCancelacionResponseFromJson(json);

@override final  int id;
@override final  int citaId;
@override final  EstadoDeSolicitud estado;
@override final  String motivo;

/// Create a copy of SolicitudCancelacionResponse
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SolicitudCancelacionResponseCopyWith<_SolicitudCancelacionResponse> get copyWith => __$SolicitudCancelacionResponseCopyWithImpl<_SolicitudCancelacionResponse>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SolicitudCancelacionResponseToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SolicitudCancelacionResponse&&(identical(other.id, id) || other.id == id)&&(identical(other.citaId, citaId) || other.citaId == citaId)&&(identical(other.estado, estado) || other.estado == estado)&&(identical(other.motivo, motivo) || other.motivo == motivo));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,citaId,estado,motivo);
}

@override
String toString() {
    return 'SolicitudCancelacionResponse(id: $id, citaId: $citaId, estado: $estado, motivo: $motivo)';
}


}

/// @nodoc
abstract mixin class _$SolicitudCancelacionResponseCopyWith<$Res> implements $SolicitudCancelacionResponseCopyWith<$Res> {
  factory _$SolicitudCancelacionResponseCopyWith(_SolicitudCancelacionResponse value, $Res Function(_SolicitudCancelacionResponse) _then) = __$SolicitudCancelacionResponseCopyWithImpl;
@override @useResult
$Res call({
 int id, int citaId, EstadoDeSolicitud estado, String motivo
});




}
/// @nodoc
class __$SolicitudCancelacionResponseCopyWithImpl<$Res>
    implements _$SolicitudCancelacionResponseCopyWith<$Res> {
  __$SolicitudCancelacionResponseCopyWithImpl(this._self, this._then);

  final _SolicitudCancelacionResponse _self;
  final $Res Function(_SolicitudCancelacionResponse) _then;

/// Create a copy of SolicitudCancelacionResponse
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? citaId = null,Object? estado = null,Object? motivo = null,}) {
  return _then(_SolicitudCancelacionResponse(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,citaId: null == citaId ? _self.citaId : citaId // ignore: cast_nullable_to_non_nullable
as int,estado: null == estado ? _self.estado : estado // ignore: cast_nullable_to_non_nullable
as EstadoDeSolicitud,motivo: null == motivo ? _self.motivo : motivo // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
