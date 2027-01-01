//
//  LoginInOut.swift
//  Authentication
//
//  Created by NGUYEN CHI CONG on 28/6/24.
//  Boardy 2.0
//

import Boardy
import Foundation

public enum LoginIO: BoardIO {
    public typealias Output = User
}

public typealias LoginInput = LoginIO.Input
public typealias LoginOutput = LoginIO.Output
public typealias LoginParameter = LoginInput
