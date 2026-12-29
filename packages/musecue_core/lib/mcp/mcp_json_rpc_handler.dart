import 'dart:convert';

import '../facade/musecue_core_facade.dart';

typedef McpToolLogCallback = void Function(
  String toolName,
  Map<String, dynamic> args,
  bool ok,
  String? error,
);

/// Pure-Dart MCP (Model Context Protocol) JSON-RPC 2.0 request handler.
/// Decoupled from HTTP/stdio transport so both the in-app loopback server and
/// the standalone stdio bridge can reuse the exact same tool/resource surface.
class McpJsonRpcHandler {
  static const String protocolVersion = '2024-11-05';
  static const String serverName = 'musecue-mcp';
  static const String serverVersion = '1.0.0';

  final MuseCueCoreFacade facade;
  final McpToolLogCallback? onToolInvoked;

  const McpJsonRpcHandler({
    required this.facade,
    this.onToolInvoked,
  });

  /// Handles a single decoded JSON-RPC message.
  /// Returns `null` for notifications (messages without an `id`).
  Future<Map<String, dynamic>?> handleRequest(
    Map<String, dynamic> request,
  ) async {
    final id = request['id'];
    final method = request['method'] as String?;
    final params =
        (request['params'] as Map<String, dynamic>?) ?? const <String, dynamic>{};

    if (method == null) {
      return _errorResponse(id, -32600, 'Invalid Request: missing method');
    }

    if (method.startsWith('notifications/')) {
      return null;
    }

    try {
      final Object result = switch (method) {
        'initialize' => {
            'protocolVersion': protocolVersion,
            'capabilities': {
              'tools': {'listChanged': false},
              'resources': {'subscribe': false, 'listChanged': false},
            },
            'serverInfo': {
              'name': serverName,
              'version': serverVersion,
            },
          },
        'ping' => const <String, dynamic>{},
        'resources/list' => {'resources': _resourceDefinitions},
        'resources/templates/list' => {
            'resourceTemplates': _resourceTemplateDefinitions,
          },
        'resources/read' => await _handleResourceRead(params),
        'tools/list' => {'tools': _toolDefinitions},
        'tools/call' => await _handleToolCall(params),
        _ => throw _JsonRpcException(-32601, 'Method not found: $method'),
      };

      if (id == null) return null;
      return {
        'jsonrpc': '2.0',
        'id': id,
        'result': result,
      };
    } on _JsonRpcException catch (e) {
      if (id == null) return null;
      return _errorResponse(id, e.code, e.message);
    } catch (e) {
      if (id == null) return null;
      return _errorResponse(id, -32000, e.toString());
    }
  }

  Map<String, dynamic> _errorResponse(Object? id, int code, String message) => {
        'jsonrpc': '2.0',
        'id': id,
        'error': {
          'code': code,
          'message': message,
        },
      };

  Future<Map<String, dynamic>> _handleResourceRead(
    Map<String, dynamic> params,
  ) async {
    final uri = params['uri'] as String?;
    if (uri == null || uri.isEmpty) {
      throw const _JsonRpcException(-32602, 'Missing resource uri');
    }

    final Object payload;
    if (uri == 'musecue://scripts') {
      final scripts = await facade.listScripts();
      payload = scripts.map((s) => s.toJson()).toList();
    } else if (uri.startsWith('musecue://scripts/')) {
      final idStr = uri.substring('musecue://scripts/'.length);
      final id = int.tryParse(idStr);
      if (id == null) {
        throw _JsonRpcException(-32602, 'Invalid script id in URI: $uri');
      }
      payload = (await facade.getScript(id)).toJson();
    } else if (uri == 'musecue://prompter/state') {
      payload = facade.getPrompterSnapshot().toJson();
    } else if (uri == 'musecue://window/state') {
      payload = facade.getWindowSnapshot().toJson();
    } else {
      throw _JsonRpcException(-32002, 'Resource not found: $uri');
    }

    return {
      'contents': [
        {
          'uri': uri,
          'mimeType': 'application/json',
          'text': jsonEncode(payload),
        },
      ],
    };
  }

  Future<Map<String, dynamic>> _handleToolCall(
    Map<String, dynamic> params,
  ) async {
    final name = params['name'] as String?;
    final args =
        (params['arguments'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    if (name == null || name.isEmpty) {
      throw const _JsonRpcException(-32602, 'Missing tool name');
    }

    try {
      final Object payload = await _dispatchTool(name, args);
      onToolInvoked?.call(name, args, true, null);
      return {
        'content': [
          {
            'type': 'text',
            'text': jsonEncode(payload),
          },
        ],
        'isError': false,
      };
    } catch (e) {
      onToolInvoked?.call(name, args, false, e.toString());
      return {
        'content': [
          {
            'type': 'text',
            'text': jsonEncode({'error': e.toString()}),
          },
        ],
        'isError': true,
      };
    }
  }

  Future<Object> _dispatchTool(String name, Map<String, dynamic> args) async {
    switch (name) {
      case 'list_scripts':
        final list = await facade.listScripts(query: args['query'] as String?);
        return list.map((s) => s.toJson()).toList();
      case 'get_script':
        final id = _requireInt(args, 'scriptId');
        return (await facade.getScript(id)).toJson();
      case 'create_script':
        final title = (args['title'] as String?) ?? '新稿件';
        final text = (args['text'] as String?) ?? '';
        final loadImmediately = args['loadImmediately'] == true;
        return (await facade.createScript(
          title: title,
          text: text,
          loadImmediately: loadImmediately,
        ))
            .toJson();
      case 'update_script':
        final id = _requireInt(args, 'scriptId');
        return (await facade.updateScript(
          scriptId: id,
          title: args['title'] as String?,
          text: args['text'] as String?,
        ))
            .toJson();
      case 'delete_script':
        final id = _requireInt(args, 'scriptId');
        await facade.deleteScript(id);
        return {'deleted': true, 'scriptId': id};
      case 'load_script':
        final id = _requireInt(args, 'scriptId');
        return (await facade.loadScript(id)).toJson();
      case 'prompter_control':
        final action = args['action'] as String?;
        if (action == null || action.isEmpty) {
          throw ArgumentError('Missing required argument: action');
        }
        return (await facade.controlPrompter(action)).toJson();
      case 'scroll_prompter':
        final req = CoreScrollRequest(
          progress: _optionalDouble(args, 'progress'),
          offset: _optionalDouble(args, 'offset'),
          delta: _optionalDouble(args, 'delta'),
        );
        if (req.progress == null && req.offset == null && req.delta == null) {
          throw ArgumentError(
            'Provide at least one of progress (0.0~1.0), offset (px), or delta (px).',
          );
        }
        return (await facade.scrollPrompter(req)).toJson();
      case 'set_prompter_settings':
        return (await facade.updatePrompterSettings(
          CorePrompterSettingsPatch(
            scrollSpeed: _optionalDouble(args, 'scrollSpeed'),
            fontSize: _optionalDouble(args, 'fontSize'),
            sideMargin: _optionalDouble(args, 'sideMargin'),
            scrollMode: args['scrollMode'] as String?,
            lineHeightEnabled: args['lineHeightEnabled'] as bool?,
            lineHeight: _optionalDouble(args, 'lineHeight'),
            mirroredX: args['mirroredX'] as bool?,
            mirroredY: args['mirroredY'] as bool?,
            showCurrentChapter: args['showCurrentChapter'] as bool?,
          ),
        ))
            .toJson();
      case 'set_window_mode':
        final mode = args['mode'] as String?;
        if (mode == null || mode.isEmpty) {
          throw ArgumentError('Missing required argument: mode');
        }
        return (await facade.setWindowMode(mode)).toJson();
      case 'set_window_options':
        return (await facade.updateWindowOptions(
          CoreWindowOptionsPatch(
            backgroundOpacity: _optionalDouble(args, 'backgroundOpacity'),
            alwaysOnTop: args['alwaysOnTop'] as bool?,
            excludeFromCapture: args['excludeFromCapture'] as bool?,
            clickThrough: args['clickThrough'] as bool?,
            notchAlignment: args['notchAlignment'] as String?,
            visible: args['visible'] as bool?,
          ),
        ))
            .toJson();
      default:
        throw _JsonRpcException(-32601, 'Unknown tool: $name');
    }
  }

  static int _requireInt(Map<String, dynamic> args, String key) {
    final val = args[key];
    if (val is int) return val;
    if (val is num) return val.toInt();
    if (val is String) {
      final parsed = int.tryParse(val);
      if (parsed != null) return parsed;
    }
    throw ArgumentError('Invalid or missing integer argument: $key');
  }

  static double? _optionalDouble(Map<String, dynamic> args, String key) {
    final val = args[key];
    if (val == null) return null;
    if (val is num) return val.toDouble();
    if (val is String) return double.tryParse(val);
    return null;
  }

  static const List<Map<String, dynamic>> _resourceDefinitions = [
    {
      'uri': 'musecue://scripts',
      'name': 'Scripts List',
      'description': 'All saved scripts in the MuseCue library.',
      'mimeType': 'application/json',
    },
    {
      'uri': 'musecue://prompter/state',
      'name': 'Prompter State',
      'description':
          'Current teleprompter state including playback, scroll progress/offset, speed, font size, and scroll mode.',
      'mimeType': 'application/json',
    },
    {
      'uri': 'musecue://window/state',
      'name': 'Desktop Window State',
      'description':
          'Current desktop window mode, opacity, capture exclusion, click-through, and notch alignment.',
      'mimeType': 'application/json',
    },
  ];

  static const List<Map<String, dynamic>> _resourceTemplateDefinitions = [
    {
      'uriTemplate': 'musecue://scripts/{id}',
      'name': 'Script Detail',
      'description': 'Full script text and metadata by scriptId.',
      'mimeType': 'application/json',
    },
  ];

  static const List<Map<String, dynamic>> _toolDefinitions = [
    {
      'name': 'list_scripts',
      'description': 'List or search scripts in MuseCue.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'query': {'type': 'string', 'description': 'Optional search keyword'},
        },
      },
    },
    {
      'name': 'get_script',
      'description': 'Read full script text and metadata by scriptId.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'scriptId': {'type': 'integer'},
        },
        'required': ['scriptId'],
      },
    },
    {
      'name': 'create_script',
      'description':
          'Create a new teleprompter script, optionally loading it into the prompter immediately.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'title': {'type': 'string'},
          'text': {'type': 'string'},
          'loadImmediately': {'type': 'boolean'},
        },
        'required': ['title', 'text'],
      },
    },
    {
      'name': 'update_script',
      'description': 'Update an existing script title and/or content.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'scriptId': {'type': 'integer'},
          'title': {'type': 'string'},
          'text': {'type': 'string'},
        },
        'required': ['scriptId'],
      },
    },
    {
      'name': 'delete_script',
      'description': 'Delete a script by scriptId.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'scriptId': {'type': 'integer'},
        },
        'required': ['scriptId'],
      },
    },
    {
      'name': 'load_script',
      'description': 'Load a script into the active teleprompter view.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'scriptId': {'type': 'integer'},
        },
        'required': ['scriptId'],
      },
    },
    {
      'name': 'prompter_control',
      'description':
          'Control playback and coarse navigation (play, pause, toggle, jumpStart, jumpEnd, scrollUp, scrollDown, pageUp, pageDown).',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'action': {
            'type': 'string',
            'enum': [
              'play',
              'pause',
              'toggle',
              'jumpStart',
              'jumpEnd',
              'scrollUp',
              'scrollDown',
              'pageUp',
              'pageDown',
            ],
          },
        },
        'required': ['action'],
      },
    },
    {
      'name': 'scroll_prompter',
      'description':
          'Precisely control teleprompter scroll amount using normalized progress (0.0 to 1.0), absolute offset (pixels), or relative delta (pixels).',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'progress': {
            'type': 'number',
            'description': 'Target scroll progress in [0.0, 1.0].',
          },
          'offset': {
            'type': 'number',
            'description': 'Target absolute scroll offset in logical pixels.',
          },
          'delta': {
            'type': 'number',
            'description':
                'Relative scroll amount in logical pixels (positive down, negative up).',
          },
        },
      },
    },
    {
      'name': 'set_prompter_settings',
      'description': 'Update teleprompter reading and scrolling configuration.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'scrollSpeed': {'type': 'number'},
          'fontSize': {'type': 'number'},
          'sideMargin': {'type': 'number'},
          'scrollMode': {
            'type': 'string',
            'enum': ['constant', 'voiceVolume', 'voiceFollow'],
          },
          'lineHeightEnabled': {'type': 'boolean'},
          'lineHeight': {'type': 'number'},
          'mirroredX': {'type': 'boolean'},
          'mirroredY': {'type': 'boolean'},
          'showCurrentChapter': {'type': 'boolean'},
        },
      },
    },
    {
      'name': 'set_window_mode',
      'description':
          'Switch desktop window mode (normal, floating, topDocked). Each mode restores its own saved bounds and options.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'mode': {
            'type': 'string',
            'enum': ['normal', 'floating', 'topDocked'],
          },
        },
        'required': ['mode'],
      },
    },
    {
      'name': 'set_window_options',
      'description':
          'Update desktop window visual/behavior options for the active mode.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'backgroundOpacity': {
            'type': 'number',
            'description': 'Background alpha in [0.15, 1.0].',
          },
          'alwaysOnTop': {'type': 'boolean'},
          'excludeFromCapture': {'type': 'boolean'},
          'clickThrough': {'type': 'boolean'},
          'notchAlignment': {
            'type': 'string',
            'enum': ['belowNotch', 'aroundNotch'],
          },
          'visible': {'type': 'boolean'},
        },
      },
    },
  ];
}

class _JsonRpcException implements Exception {
  final int code;
  final String message;

  const _JsonRpcException(this.code, this.message);

  @override
  String toString() => message;
}
