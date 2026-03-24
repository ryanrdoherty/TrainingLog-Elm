module Types.Auth exposing (AuthState(..), Token)

import Types.User exposing (Profile, User)


type alias Token =
    String


type AuthState
    = Unauthenticated
    | LoadingUser Token
    | Authenticated Token User Profile
