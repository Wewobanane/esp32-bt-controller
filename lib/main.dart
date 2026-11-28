import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'dart:typed_data';
import 'package:permission_handler/permission_handler.dart';

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ESP32 BT Controller',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: BluetoothControlPage(),
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await [
    Permission.bluetooth,
    Permission.bluetoothScan,
    Permission.bluetoothConnect,
    Permission.location,
  ].request();

  runApp(MyApp());
}

class BluetoothControlPage extends StatefulWidget {
  @override
  _BluetoothControlPageState createState() => _BluetoothControlPageState();
}

class _BluetoothControlPageState extends State<BluetoothControlPage> {
  BluetoothConnection? connection;
  bool isConnecting = false;
  bool isConnected = false;
  String connectionStatus = "Disconnected";
  BluetoothDevice? connectedDevice;

  @override
  void initState() {
    super.initState();
    _connectToESP32();
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  Future<void> _connectToESP32() async {
    setState(() {
      isConnecting = true;
      connectionStatus = "Searching for devices...";
    });

    try {
      List<BluetoothDevice> devices = await FlutterBluetoothSerial.instance
          .getBondedDevices();

      if (devices.isEmpty) {
        setState(() {
          isConnecting = false;
          connectionStatus = "No bonded devices found!";
        });
        return;
      }

      // Try to find the device named "ESP32Car"
      BluetoothDevice? selectedDevice;
      try {
        selectedDevice = devices.firstWhere(
          (device) => device.name == "ESP32Car",
        );
      } catch (e) {
        selectedDevice = devices.first;
      }

      if (selectedDevice != null) {
        setState(() {
          connectionStatus = "Connecting to ${selectedDevice!.name}...";
        });

        await BluetoothConnection.toAddress(selectedDevice!.address)
            .then((connection) {
              setState(() {
                this.connection = connection;
                isConnected = true;
                isConnecting = false;
                connectionStatus = "Connected to ${selectedDevice!.name}";
                connectedDevice = selectedDevice;
              });
            })
            .catchError((error) {
              setState(() {
                isConnecting = false;
                connectionStatus = "Failed to connect: ${error.toString()}";
              });
            });

        // Listen for disconnection
        connection?.input?.listen(
          null,
          onDone: () {
            setState(() {
              isConnected = false;
              connectionStatus = "Disconnected";
              connectedDevice = null;
            });
          },
        );
      }
    } catch (e) {
      setState(() {
        isConnecting = false;
        connectionStatus = "Error: ${e.toString()}";
      });
    }
  }

  Future<void> _disconnect() async {
    await connection?.close();
    setState(() {
      isConnected = false;
      connectionStatus = "Disconnected";
      connectedDevice = null;
    });
  }

  void sendCommand(String command) {
    if (connection != null && connection!.isConnected) {
      try {
        connection!.output.add(Uint8List.fromList(command.codeUnits));
        connection!.output.allSent.then((_) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Command "$command" sent'),
              duration: Duration(milliseconds: 400),
            ),
          );
        });
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send command: $e'),
            duration: Duration(seconds: 1),
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Not connected to any device'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  Widget controlButton(String label, String command, Color color) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        minimumSize: Size(100, 60),
      ),
      onPressed: () => sendCommand(command),
      child: Text(label, style: TextStyle(fontSize: 20)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('ESP32 Car Controller'),
        backgroundColor: Colors.teal,
        actions: [
          IconButton(
            icon: Icon(
              isConnected
                  ? Icons.bluetooth_connected
                  : Icons.bluetooth_disabled,
            ),
            onPressed: isConnected ? _disconnect : _connectToESP32,
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              connectionStatus,
              style: TextStyle(
                fontSize: 18,
                color: isConnected ? Colors.green : Colors.red,
              ),
            ),
            SizedBox(height: 20),
            if (isConnecting)
              CircularProgressIndicator()
            else if (isConnected)
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  controlButton("Forward", "F", Colors.green),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      controlButton("Left", "L", Colors.blue),
                      SizedBox(width: 20),
                      controlButton("Stop", "S", Colors.red),
                      SizedBox(width: 20),
                      controlButton("Right", "R", Colors.blue),
                    ],
                  ),
                  controlButton("Backward", "B", Colors.orange),
                ],
              )
            else
              ElevatedButton(
                onPressed: _connectToESP32,
                child: Text("Reconnect"),
              ),
          ],
        ),
      ),
    );
  }
}
