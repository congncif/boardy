//
//  LogoutInOut.swift
//  Authentication
//
//  Created by NGUYEN CHI CONG on 22/8/24.
//  Boardy 2.0
//

import Boardy
import Foundation

public enum LogoutIO: BoardIO {
    public typealias Output = User?
}

public typealias LogoutInput = LogoutIO.Input
public typealias LogoutOutput = LogoutIO.Output
public typealias LogoutParameter = BlockTaskParameter<LogoutInput, LogoutOutput>
