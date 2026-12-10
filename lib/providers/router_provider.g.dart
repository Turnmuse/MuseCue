// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'router_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(MuseCueRouter)
final museCueRouterProvider = MuseCueRouterProvider._();

final class MuseCueRouterProvider
    extends $NotifierProvider<MuseCueRouter, GoRouter> {
  MuseCueRouterProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'museCueRouterProvider',
        isAutoDispose: false,
        dependencies: <ProviderOrFamily>[themesProvider],
        $allTransitiveDependencies: <ProviderOrFamily>[
          MuseCueRouterProvider.$allTransitiveDependencies0,
          MuseCueRouterProvider.$allTransitiveDependencies1,
        ],
      );

  static final $allTransitiveDependencies0 = themesProvider;
  static final $allTransitiveDependencies1 =
      ThemesProvider.$allTransitiveDependencies0;

  @override
  String debugGetCreateSourceHash() => _$museCueRouterHash();

  @$internal
  @override
  MuseCueRouter create() => MuseCueRouter();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GoRouter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GoRouter>(value),
    );
  }
}

String _$museCueRouterHash() => r'11e859188cac5e59684de3d5238a65431d22ce89';

abstract class _$MuseCueRouter extends $Notifier<GoRouter> {
  GoRouter build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<GoRouter, GoRouter>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<GoRouter, GoRouter>,
              GoRouter,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
