module Pages.VerifyEmail exposing (Model, Msg(..), Status(..), init, view)

import Html exposing (Html, a, div, h2, p, text)
import Html.Attributes exposing (class, href)


type alias Model =
    { status : Status }


type Status
    = Verifying
    | Success
    | Failure


type Msg
    = VerifyResult (Result () String)


init : Model
init =
    { status = Verifying }


view : Model -> Html Msg
view model =
    div [ class "simple-page" ]
        [ h2 [] [ text "Email Verification" ]
        , case model.status of
            Verifying ->
                p [] [ text "Verifying your email…" ]

            Success ->
                div []
                    [ p [ class "form-success" ] [ text "Email verified! You are now signed in." ]
                    , a [ href "/activities", class "btn btn--primary" ] [ text "Go to Activities" ]
                    ]

            Failure ->
                div []
                    [ p [ class "form-error" ] [ text "Verification failed. The link may have expired." ]
                    , a [ href "/login", class "btn btn--ghost" ] [ text "Back to Login" ]
                    ]
        ]
