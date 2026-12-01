import 'package:flutter/material.dart';
import 'package:online_remote/app/theme.dart';
import 'package:online_remote/core/models/remote_device.dart';
import 'package:online_remote/core/utils/network_validators.dart';

/// Kết quả người dùng nhập từ form Thêm thủ công bằng IP.
class ManualDeviceInput {
  const ManualDeviceInput({
    required this.name,
    required this.ip,
    required this.port,
    required this.deviceType,
    required this.protocol,
    this.macAddress,
  });

  final String name;
  final String ip;
  final int port;
  final DeviceType deviceType;
  final ProtocolType protocol;
  final String? macAddress;
}

/// Bottom sheet nhập địa chỉ IP thủ công cho TV / Máy chiếu trong LAN.
class ManualIpSheet extends StatefulWidget {
  const ManualIpSheet({super.key});

  @override
  State<ManualIpSheet> createState() => _ManualIpSheetState();
}

class _ManualIpSheetState extends State<ManualIpSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _ipCtrl = TextEditingController();
  final _portCtrl = TextEditingController(text: '3000');
  final _macCtrl = TextEditingController();

  DeviceType _deviceType = DeviceType.tv;
  ProtocolType _protocol = ProtocolType.lgWebOs;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ipCtrl.dispose();
    _portCtrl.dispose();
    _macCtrl.dispose();
    super.dispose();
  }

  void _onProtocolChanged(ProtocolType? value) {
    if (value == null) return;
    setState(() {
      _protocol = value;
      _portCtrl.text = NetworkValidators.defaultPortForProtocol(value).toString();
      if (value == ProtocolType.pjlink) {
        _deviceType = DeviceType.projector;
      }
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final port = int.tryParse(_portCtrl.text.trim()) ??
        NetworkValidators.defaultPortForProtocol(_protocol);
    Navigator.of(context).pop(
      ManualDeviceInput(
        name: _nameCtrl.text.trim(),
        ip: _ipCtrl.text.trim(),
        port: port,
        deviceType: _deviceType,
        protocol: _protocol,
        macAddress: _macCtrl.text.trim().isEmpty ? null : _macCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTokens.spaceMd,
        AppTokens.spaceMd,
        AppTokens.spaceMd,
        AppTokens.spaceMd + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Thêm thiết bị bằng IP',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppTokens.spaceMd),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tên gợi nhớ (ví dụ: TV Phòng khách)',
                ),
              ),
              const SizedBox(height: AppTokens.spaceSm + 4),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<DeviceType>(
                      initialValue: _deviceType,
                      decoration: const InputDecoration(labelText: 'Loại'),
                      items: const [
                        DropdownMenuItem(
                          value: DeviceType.tv,
                          child: Text('TV'),
                        ),
                        DropdownMenuItem(
                          value: DeviceType.projector,
                          child: Text('Máy chiếu'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _deviceType = v);
                      },
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm + 4),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<ProtocolType>(
                      initialValue: _protocol,
                      decoration: const InputDecoration(labelText: 'Giao thức'),
                      items: ProtocolType.values
                          .where((p) => p != ProtocolType.demo)
                          .map(
                            (p) => DropdownMenuItem(
                              value: p,
                              child: Text(
                                NetworkValidators.protocolDisplayName(p),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _onProtocolChanged,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceSm + 4),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _ipCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Địa chỉ IP nội bộ *',
                        hintText: '192.168.1.50',
                      ),
                      validator: (v) {
                        final raw = (v ?? '').trim();
                        if (!NetworkValidators.isPrivateLanIp(raw)) {
                          return 'Nhập IP LAN hợp lệ (192.168.x.x / 10.x.x.x)';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceSm + 4),
                  Expanded(
                    child: TextFormField(
                      controller: _portCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Cổng'),
                      validator: (v) {
                        final port = int.tryParse((v ?? '').trim());
                        if (port == null || port <= 0 || port > 65535) {
                          return 'Cổng 1-65535';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceSm + 4),
              TextFormField(
                controller: _macCtrl,
                decoration: const InputDecoration(
                  labelText: 'Địa chỉ MAC (tùy chọn, dùng Wake-on-LAN)',
                  hintText: 'AA:BB:CC:DD:EE:FF',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  if (NetworkValidators.normalizeMac(v) == null) {
                    return 'MAC không đúng định dạng';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppTokens.spaceLg),
              FilledButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.add_link),
                label: const Text('Kiểm tra & Lưu thiết bị'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
