import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:musecue_core/musecue_core.dart';

class PrompterScrollMetrics {
  final double offset;
  final double maxScrollExtent;
  final bool isAttached;

  const PrompterScrollMetrics({
    this.offset = 0,
    this.maxScrollExtent = 0,
    this.isAttached = false,
  });

  double get progress {
    if (maxScrollExtent <= 0) return 0;
    return (offset / maxScrollExtent).clamp(0.0, 1.0);
  }
}

/// Bridges live scroll metrics and remote/MCP scroll commands between the
/// active shared [PrompterScreen] and [MuseCueCoreFacade].
class PrompterScrollBridgeNotifier extends Notifier<PrompterScrollMetrics> {
  final _requests = StreamController<CoreScrollRequest>.broadcast();

  @override
  PrompterScrollMetrics build() {
    ref.onDispose(_requests.close);
    return const PrompterScrollMetrics();
  }

  Stream<CoreScrollRequest> get requests => _requests.stream;

  void setAttached(bool attached) {
    if (state.isAttached == attached) return;
    state = PrompterScrollMetrics(
      offset: attached ? state.offset : 0,
      maxScrollExtent: attached ? state.maxScrollExtent : 0,
      isAttached: attached,
    );
  }

  void reportMetrics({
    required double offset,
    required double maxScrollExtent,
  }) {
    if ((state.offset - offset).abs() < 0.5 &&
        (state.maxScrollExtent - maxScrollExtent).abs() < 0.5 &&
        state.isAttached) {
      return;
    }
    state = PrompterScrollMetrics(
      offset: offset,
      maxScrollExtent: maxScrollExtent < 0 ? 0 : maxScrollExtent,
      isAttached: true,
    );
  }

  void requestScroll(CoreScrollRequest request) {
    _requests.add(request);
  }
}

final prompterScrollBridgeProvider =
    NotifierProvider<PrompterScrollBridgeNotifier, PrompterScrollMetrics>(
  PrompterScrollBridgeNotifier.new,
);
