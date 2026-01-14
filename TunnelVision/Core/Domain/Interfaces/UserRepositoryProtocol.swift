//
//  UserRepositoryProtocol.swift
//  TunnelVision
//
//  Domain interface defining user data operations.
//  Implemented by SupabaseUserRepository in the Data layer.
//

import Foundation

protocol UserRepositoryProtocol {
    func fetchUser(id: UUID) async throws -> AppUser
    func fetchCurrentUser() async throws -> AppUser?
    func updateUser(_ user: AppUser) async throws -> AppUser
    func deleteUser(id: UUID) async throws
}
