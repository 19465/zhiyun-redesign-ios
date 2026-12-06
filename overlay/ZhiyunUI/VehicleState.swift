import Foundation

// MARK: - 车况模型（serviceType = 911）
//
// 字段名与奇瑞 TSP 协议完全一致（见 Resources/data/SERVICE_911.txt）。
// 协议里所有数值都是字符串，"1" / "0" 表示开关状态。
// 语义集中在这里，抓到真车报文后只需改本文件的映射，不必动 UI。

struct VehicleState {

    // 身份
    var vin = ""
    var licensePlate = ""
    var systemDatetime = ""
    var online = false
    var seq = ""

    // 车锁 / 车门
    var locked = false            // doorLock: 1 = 已闭锁
    var frontLeftDoor = false
    var frontRightDoor = false
    var backLeftDoor = false
    var backRightDoor = false
    var trunkDoor = false
    var hood = false
    var trunkLocked = false

    // 车窗 / 天窗
    var frontLeftWindow = false
    var frontRightWindow = false
    var backLeftWindow = false
    var backRightWindow = false
    var sunroof = false

    // 动力
    var engineRunning = false
    var vehicleStartState = false
    var odometer = ""             // 总里程 km
    var oilSurplus = ""           // 油量 %
    var electricitySurplus = ""   // 电量 %
    var mileageSurplus = ""       // 剩余续航 km
    var electricityMileage = ""
    var averageFuel = ""
    var averageElectricity = ""
    var remainingCharge = ""
    var charging = false
    var chargingGun = false

    // 空调 / 舒适
    var airOn = false
    var airPurification = false
    var pSeatHeating = false
    var pSeatVentilate = false
    var dSeatHeating = false
    var dSeatVentilate = false
    var fWinHeating = false
    var rWinHeating = false
    var waterTemp = ""

    // 胎压
    var tyreUnit = "bar"
    var lFrontTyre = "", rFrontTyre = "", lRearTyre = "", rRearTyre = ""
    var lFrontTyreTemp = "", rFrontTyreTemp = "", lRearTyreTemp = "", rRearTyreTemp = ""
    var lFrontTyreCall = "", rFrontTyreCall = "", lRearTyreCall = "", rRearTyreCall = ""

    // 位置
    var lat = "", lon = ""

    // 泊车（AVP）
    var parkingMode = ""
    var parkingDirection = ""
    var parkingStatus = ""
    var parkingResult = ""
    var parkingReason = ""
    var parkingModes = ""

    // 升级
    var upgradeStatus = ""

    // MARK: 构造

    init() {}

    init(dict raw: [String: Any]) {
        func s(_ k: String) -> String {
            if let v = raw[k] as? String { return v }
            if let v = raw[k] as? NSNumber { return v.stringValue }
            return ""
        }
        func b(_ k: String) -> Bool { s(k) == "1" }

        vin = s("vin")
        licensePlate = s("licensePlate")
        systemDatetime = s("systemDatetime")
        online = b("online")
        seq = s("seq")

        locked = b("doorLock")
        frontLeftDoor = b("frontLeftDoor")
        frontRightDoor = b("frontRightDoor")
        backLeftDoor = b("backLeftDoor")
        backRightDoor = b("backRightDoor")
        trunkDoor = b("trunkDoor")
        hood = b("hood")
        trunkLocked = b("trunkLock")

        frontLeftWindow = b("frontLeftWindowState")
        frontRightWindow = b("frontRightWindowState")
        backLeftWindow = b("backLeftWindowState")
        backRightWindow = b("backRightWindowState")
        sunroof = b("sunroofState")

        engineRunning = b("engineState")
        vehicleStartState = b("vehicleStartState")
        odometer = s("odometer")
        oilSurplus = s("oilSurplus")
        electricitySurplus = s("electricitySurplus")
        mileageSurplus = s("mileageSurplus")
        electricityMileage = s("electricitymileage")
        averageFuel = s("averageFuel")
        averageElectricity = s("averageElectricity")
        remainingCharge = s("remainingCharge")
        charging = b("chargingFlag")
        chargingGun = b("chargingGun")

        airOn = b("airState")
        airPurification = b("airPurification")
        pSeatHeating = b("pSeatHeatingState")
        pSeatVentilate = b("pSeatVentilateState")
        dSeatHeating = b("dSeatHeatingState")
        dSeatVentilate = b("dSeatVentilateState")
        fWinHeating = b("fWinHeatingState")
        rWinHeating = b("rWinHeatingState")
        waterTemp = s("waterTempCall")

        if !s("tyreUnit").isEmpty { tyreUnit = s("tyreUnit") }
        lFrontTyre = s("lFrontTyre");  rFrontTyre = s("rFrontTyre")
        lRearTyre  = s("lRearTyre");   rRearTyre  = s("rRearTyre")
        lFrontTyreTemp = s("lFrontTyreTemp"); rFrontTyreTemp = s("rFrontTyreTemp")
        lRearTyreTemp  = s("lRearTyreTemp");  rRearTyreTemp  = s("rRearTyreTemp")
        lFrontTyreCall = s("lFrontTyreCall"); rFrontTyreCall = s("rFrontTyreCall")
        lRearTyreCall  = s("lRearTyreCall");  rRearTyreCall  = s("rRearTyreCall")

        lat = s("lat"); lon = s("lon")

        parkingMode = s("parkingMode")
        parkingDirection = s("parkingDirection")
        parkingStatus = s("parkingStatus")
        parkingResult = s("parkingResult")
        parkingReason = s("parkingReason")
        parkingModes = s("parkingModes")

        upgradeStatus = s("upgradeStatus")
    }

    // MARK: 派生状态

    var openWindowCount: Int {
        [frontLeftWindow, frontRightWindow, backLeftWindow, backRightWindow].filter { $0 == true }.count
    }

    var anyDoorOpen: Bool {
        frontLeftDoor || frontRightDoor || backLeftDoor || backRightDoor || trunkDoor || hood
    }

    /// "已锁车" / "未锁车"
    var lockLabel: String { locked ? "已锁车" : "未锁车" }
    var engineLabel: String { engineRunning ? "已启动" : "已熄火" }
    var windowLabel: String { openWindowCount == 0 ? "车窗已关" : "车窗开 \(openWindowCount)" }
    var airLabel: String { airOn ? "空调开" : "空调关" }

    var tyreWarning: String? {
        let lows = [
            ("左前", lFrontTyre, lFrontTyreCall),
            ("右前", rFrontTyre, rFrontTyreCall),
            ("左后", lRearTyre, lRearTyreCall),
            ("右后", rRearTyre, rRearTyreCall)
        ].filter { name, value, call in
            if call == "1" { return true }
            if let v = Double(value), v > 0, v < 1.9 { return true }
            return false
        }.map { $0.0 }
        return lows.isEmpty ? nil : "\(lows.joined(separator: "/")) 胎压异常"
    }

    // MARK: 给前端的 JSON

    var json: [String: Any] {
        [
            "vin": vin,
            "licensePlate": licensePlate,
            "systemDatetime": systemDatetime,
            "online": online,
            "locked": locked,
            "lockLabel": lockLabel,
            "frontLeftDoor": frontLeftDoor,
            "frontRightDoor": frontRightDoor,
            "backLeftDoor": backLeftDoor,
            "backRightDoor": backRightDoor,
            "trunkDoor": trunkDoor,
            "hood": hood,
            "frontLeftWindow": frontLeftWindow,
            "frontRightWindow": frontRightWindow,
            "backLeftWindow": backLeftWindow,
            "backRightWindow": backRightWindow,
            "sunroof": sunroof,
            "openWindowCount": openWindowCount,
            "windowLabel": windowLabel,
            "engineRunning": engineRunning,
            "engineLabel": engineLabel,
            "vehicleStartState": vehicleStartState,
            "odometer": odometer,
            "oilSurplus": oilSurplus,
            "electricitySurplus": electricitySurplus,
            "mileageSurplus": mileageSurplus,
            "electricityMileage": electricityMileage,
            "averageFuel": averageFuel,
            "averageElectricity": averageElectricity,
            "remainingCharge": remainingCharge,
            "charging": charging,
            "chargingGun": chargingGun,
            "airOn": airOn,
            "airLabel": airLabel,
            "airPurification": airPurification,
            "pSeatHeating": pSeatHeating,
            "pSeatVentilate": pSeatVentilate,
            "dSeatHeating": dSeatHeating,
            "dSeatVentilate": dSeatVentilate,
            "fWinHeating": fWinHeating,
            "rWinHeating": rWinHeating,
            "waterTemp": waterTemp,
            "tyreUnit": tyreUnit,
            "tyres": [
                ["pos": "左前", "v": lFrontTyre, "t": lFrontTyreTemp, "w": lFrontTyreCall == "1"],
                ["pos": "右前", "v": rFrontTyre, "t": rFrontTyreTemp, "w": rFrontTyreCall == "1"],
                ["pos": "左后", "v": lRearTyre, "t": lRearTyreTemp, "w": lRearTyreCall == "1"],
                ["pos": "右后", "v": rRearTyre, "t": rRearTyreTemp, "w": rRearTyreCall == "1"]
            ],
            "tyreWarning": tyreWarning ?? "",
            "lat": lat,
            "lon": lon,
            "parkingMode": parkingMode,
            "parkingStatus": parkingStatus,
            "parkingModes": parkingModes,
            "upgradeStatus": upgradeStatus
        ]
    }
}
