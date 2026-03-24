module Components.Modal exposing (view)

import Html exposing (Html, div)
import Html.Attributes exposing (class)
import Html.Events exposing (custom, onClick)
import Json.Decode as Decode


view : msg -> Html msg -> Html msg
view onClose content =
    div [ class "modal-backdrop", onClick onClose ]
        [ div
            [ class "modal-dialog"
            , custom "click"
                (Decode.succeed
                    { message = onClose
                    , stopPropagation = True
                    , preventDefault = False
                    }
                )
            ]
            [ content ]
        ]
