module Pages.AuthCallback exposing (view)

import Html exposing (Html, div, p, text)
import Html.Attributes exposing (class)


view : Html msg
view =
    div [ class "simple-page" ]
        [ p [] [ text "Signing in…" ] ]
