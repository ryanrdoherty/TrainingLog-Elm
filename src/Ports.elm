port module Ports exposing (clearToken, saveToken)


port saveToken : String -> Cmd msg


port clearToken : () -> Cmd msg
