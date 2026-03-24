module Components.Nav exposing (view)

import Html exposing (Html, a, button, div, span, text)
import Html.Attributes exposing (class, href)
import Html.Events exposing (onClick)


view : String -> msg -> Html msg
view userEmail onLogOut =
    div [ class "nav" ]
        [ span [ class "nav__logo" ] [ text "Sports Log" ]
        , div [ class "nav__links" ]
            [ a [ href "/profile", class "nav__link" ] [ text "Profile" ]
            , button [ class "btn btn--ghost nav__logout", onClick onLogOut ] [ text "Log Out" ]
            ]
        ]
